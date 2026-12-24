import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf_cos/pdf_cos.dart';

import 'pdf_font.dart';
import 'pdf_unpack.dart';

// Walks the drawing commands of a PDF page and keeps what reading needs:
// each character with its place, and the straight lines (tables). Text
// that a person does not see is left out: drawn invisibly (also the text a
// scanner's software guessed behind a picture), on a hidden layer, or
// outside the page.

/// A character on a page, y upwards. [x] and [y] are where its base line
/// starts (vertical text: the middle of its upper edge).
class Glyph {
  Glyph(
    this.text,
    this.x,
    this.y,
    this.width,
    this.size, {
    required this.vertical,
    this.run = 0,
  });

  final String text;
  final double x;
  final double y;
  final double width;
  final double size;
  final bool vertical;

  /// Which command drew it.
  final int run;

  double get left => vertical ? x - size / 2 : x;
  double get right => vertical ? x + size / 2 : x + width;
  double get centerX => vertical ? x : x + width / 2;
  double get centerY => vertical ? y - size / 2 : y + size * 0.35;
}

/// A box on a page.
typedef Box = ({double left, double bottom, double right, double top});

Box _boxAround(double x0, double y0, double x1, double y1) => (
  left: math.min(x0, x1),
  bottom: math.min(y0, y1),
  right: math.max(x0, x1),
  top: math.max(y0, y1),
);

/// A straight line from [from] to [to], at [at] on the other axis.
typedef Rule = ({double at, double from, double to});

/// What a page shows.
class PageContent {
  /// The characters in the page's main direction, in drawing order.
  final glyphs = <Glyph>[];

  /// Text in other directions (a watermark, a label on its side), one
  /// string per run.
  final turned = <String>[];

  final horizontal = <Rule>[];
  final verticals = <Rule>[];

  /// Where small drawings with curves and small pictures are.
  final shapes = <Box>[];

  /// Whether a part of it is damaged, so that text can be missing.
  bool cut = false;

  /// Whether it shows something else than text.
  bool hasPicture = false;

  /// The area of its pictures, as a share of the page. Parts of a page that
  /// was scanned in strips add up.
  double pictures = 0;

  /// Whether text was left out because something is drawn over it, it is cut
  /// off, or it only cuts out a shape in which nothing is painted.
  bool covered = false;

  /// Whether something is drawn over text and it is not known if the text
  /// can still be seen.
  bool maybeCovered = false;

  /// Its lower and upper edge.
  double bottom = 0;
  double top = 0;
}

/// More than any page people read; a page with more is refused.
const _maxOperations = 3000000;
const _maxCharacters = 200000;
const _maxRules = 20000;
const _maxDepth = 12;

class _State {
  _State();
  _State.of(_State s)
    : ctm = s.ctm,
      font = s.font,
      size = s.size,
      charSpace = s.charSpace,
      wordSpace = s.wordSpace,
      scale = s.scale,
      leading = s.leading,
      rise = s.rise,
      mode = s.mode,
      clip = s.clip,
      clipIsBox = s.clipIsBox,
      strength = s.strength,
      blends = s.blends,
      masked = s.masked,
      pattern = s.pattern,
      group = s.group,
      lineWidth = s.lineWidth,
      cut = s.cut,
      nextCut = s.nextCut;

  PdfMatrix ctm = PdfMatrix.identity;
  PdfFont? font;
  double size = 0;
  double charSpace = 0;
  double wordSpace = 0;
  double scale = 1;
  double leading = 0;
  double rise = 0;
  int mode = 0;

  /// What is outside this box is cut off; [clipIsBox] says whether all
  /// inside is shown.
  Box? clip;
  bool clipIsBox = true;

  /// What it draws can be seen through: by one of these settings, a pattern,
  /// or those of the drawing it is part of.
  double strength = 1;
  bool blends = false;
  bool masked = false;
  bool pattern = false;
  bool group = false;

  /// The letters that cut off what is painted now, and those that will at
  /// the end of this text.
  _Cut? cut;
  _Cut? nextCut;
  double lineWidth = 1;
  bool get opaque => strength >= 1 && !blends && !masked && !pattern && !group;
}

/// Letters that only cut out their shape. They can be seen where something
/// is painted into them: a pattern, a picture.
class _Cut {
  final painted = <Box>[];
}

/// Reads the pages of [document].
class PageReader {
  PageReader(this.cos);

  final CosDocument cos;

  /// The pages in order, each with what it inherits from the groups it is
  /// in. At most [most] + 1 are collected. A null stands for a part of the
  /// list that is missing.
  List<CosDictionary?> pages(int most) {
    const inherited = ['Resources', 'MediaBox', 'CropBox'];
    final out = <CosDictionary?>[];
    final seen = Set<CosDictionary>.identity();
    final open = <(CosObject?, Map<String, CosObject>)>[
      (cos.catalog['Pages'], const {}),
    ];
    while (open.isNotEmpty && out.length <= most) {
      final (o, above) = open.removeLast();
      final node = cos.resolve(o);
      final kids = node is CosDictionary ? cos.resolve(node['Kids']) : null;
      if (node is! CosDictionary ||
          // A group without its pages, or one that is in itself.
          kids is! CosArray &&
              (node['Kids'] != null ||
                  _name(cos.resolve(node['Type'])) == 'Pages') ||
          kids is CosArray && !seen.add(node)) {
        out.add(null);
        continue;
      }
      final here = {
        ...above,
        for (final k in inherited)
          if (node[k] case final v? when cos.resolve(v) is! CosNull) k: v,
      };
      if (kids is CosArray) {
        for (final k in kids.items.reversed) {
          open.add((k, here));
        }
      } else {
        out.add(CosDictionary({...node.entries, ...here}));
      }
    }
    return out;
  }

  final _fonts = Map<CosDictionary, PdfFont>.identity();
  late final Set<CosReference> _hiddenLayers = _layersOff();
  late final Set<CosReference> _shownLayers = _layerList('ON');
  late final bool _layersHidden = _layerDefault();

  /// Drawings already unpacked once.
  final _checked = Set<CosStream>.identity();

  // Of the page being read.
  late Box _box;
  late List<_Run> _runs;

  /// Boxes that hide what was drawn before them: how many [_runs] that is.
  /// Those that are not [sure] have another shape inside the box.
  late List<({int before, Box box, bool sure})> _covers;
  late PageContent _out;
  var _operations = 0;
  var _characters = 0;

  /// Reads one of [pages].
  PageContent read(CosDictionary page) {
    _box = _boxOfPage(page);
    _runs = [];
    _covers = [];
    _out = PageContent();
    _operations = 0;
    _characters = 0;
    final resources = cos.resolve(page['Resources']);
    _walk(
      _content(page),
      resources is CosDictionary ? resources : CosDictionary(),
      _State(),
      0,
    );
    _turn();
    return _out;
  }

  /// The part of the page that is shown.
  Box _boxOfPage(CosDictionary page) {
    Box? box(String key) {
      final list = cos.resolve(page[key]);
      if (list is! CosArray || list.length < 4) return null;
      final n = [for (final v in list.items.take(4)) _num(cos.resolve(v))];
      final b = _boxAround(n[0], n[1], n[2], n[3]);
      return b.right > b.left && b.top > b.bottom ? b : null;
    }

    return box('CropBox') ??
        box('MediaBox') ??
        (left: 0, bottom: 0, right: 612, top: 792);
  }

  /// The page's commands.
  Uint8List _content(CosDictionary page) {
    final contents = cos.resolve(page['Contents']);
    if (page['Contents'] == null) return Uint8List(0);
    final out = BytesBuilder(copy: false);
    for (final item in contents is CosArray ? contents.items : [contents]) {
      final part = cos.resolve(item);
      if (part is! CosStream) {
        _out.cut = true;
        continue;
      }
      out.add(_unpacked(part));
      out.addByte(0x0a);
    }
    return out.takeBytes();
  }

  /// The bytes of [part]. The package takes what it gets of a part that
  /// ends too early; this notes it.
  Uint8List _unpacked(CosStream part) {
    final filter = cos.resolve(part.dictionary['Filter']);
    final only = filter is CosArray && filter.length == 1
        ? cos.resolve(filter[0])
        : filter;
    if (!cos.isEncrypted &&
        fits(part.rawBytes) &&
        const {'FlateDecode', 'Fl'}.contains(_name(only)) &&
        part.rawBytes.isNotEmpty) {
      try {
        inflateZlib(part.rawBytes, strict: true);
      } on Exception {
        _out.cut = true;
      }
    }
    return unpack(cos, part);
  }

  void _walk(Uint8List content, CosDictionary resources, _State s, int depth) {
    final cursor = ContentStreamParser.cursor(content);
    final saved = <_State>[];
    // Marked content: whether each open one is hidden.
    final marks = <bool>[];
    var hidden = 0;
    var text = PdfMatrix.identity;
    var line = PdfMatrix.identity;
    // The current path, its lines on the page.
    var path = <(double, double, double, double)>[];
    var boxes = <(double, double, double, double)>[];
    var (px, py, sx, sy) = (0.0, 0.0, 0.0, 0.0);
    // The corners of its curves, on the page.
    Box? round;
    // The path will cut off what follows.
    var clips = false;

    void curve(double x, double y) {
      final (ax, ay) = s.ctm.apply(x, y);
      final r = round;
      round = r == null
          ? _boxAround(ax, ay, ax, ay)
          : (
              left: math.min(r.left, ax),
              bottom: math.min(r.bottom, ay),
              right: math.max(r.right, ax),
              top: math.max(r.top, ay),
            );
    }

    void move(double x, double y) {
      line = line.preTranslated(x, y);
      text = line;
    }

    void show(CosObject o) {
      if (o is CosString) {
        text = _show(o.bytes, s, text, hidden: hidden > 0);
      }
    }

    // Ends the path, after drawing it.
    void end() {
      if (clips) _clip(path, boxes, round, s);
      clips = false;
      round = null;
      path = [];
      boxes = [];
    }

    void paint({required bool stroke, required bool fill}) {
      if (hidden == 0) {
        if (s.cut != null) {
          if (_around(path, boxes, round, s.ctm) case final b?) {
            _into(b, s, more: stroke ? s.lineWidth * s.ctm.scaleFactor / 2 : 0);
          }
        }
        _rules(path, boxes, s.ctm, stroke: stroke, fill: fill);
        if (fill && round == null) _cover(path, boxes, s);
        if (round case final r?) {
          if (fill && s.opaque) {
            final around = _around(path, boxes, r, s.ctm)!;
            _addCover(_both(around, s.clip), sure: false);
          }
          _out.hasPicture = true;
          _shape(r);
        }
      }
      end();
    }

    while (true) {
      final op = cursor.nextOperation();
      if (op == null) break;
      if (++_operations > _maxOperations) throw const PageTooLarge();
      final o = op.operands;
      double n(int i) => i < o.length ? _num(o[i]) : 0;
      switch (op.operator) {
        case 'q':
          if (saved.length < 1000) saved.add(_State.of(s));
        case 'Q':
          if (saved.isNotEmpty) s = saved.removeLast();
        case 'cm':
          s.ctm = PdfMatrix(
            n(0),
            n(1),
            n(2),
            n(3),
            n(4),
            n(5), //
          ).concat(s.ctm);
        case 'BT':
          text = line = PdfMatrix.identity;
        case 'ET':
          if (s.nextCut != null) {
            // Only what both cut out can be seen now.
            if (s.cut != null) _out.maybeCovered = true;
            s
              ..cut = s.nextCut
              ..nextCut = null;
          }
        case 'w':
          s.lineWidth = n(0);
        case 'Tf':
          s.size = n(1);
          s.font = o.isNotEmpty && o[0] is CosName
              ? _font(resources, (o[0] as CosName).value)
              : null;
        case 'Tc':
          s.charSpace = n(0);
        case 'Tw':
          s.wordSpace = n(0);
        case 'Tz':
          s.scale = n(0) / 100;
        case 'TL':
          s.leading = n(0);
        case 'Ts':
          s.rise = n(0);
        case 'Tr':
          s.mode = n(0).toInt();
        case 'Td':
          move(n(0), n(1));
        case 'TD':
          s.leading = -n(1);
          move(n(0), n(1));
        case 'Tm':
          text = line = PdfMatrix(n(0), n(1), n(2), n(3), n(4), n(5));
        case 'T*':
          move(0, -s.leading);
        case 'Tj':
          if (o.isNotEmpty) show(o[0]);
        case "'":
          move(0, -s.leading);
          if (o.isNotEmpty) show(o[0]);
        case '"':
          s.wordSpace = n(0);
          s.charSpace = n(1);
          move(0, -s.leading);
          if (o.length > 2) show(o[2]);
        case 'TJ':
          if (o.isEmpty || o[0] is! CosArray) break;
          for (final item in (o[0] as CosArray).items) {
            if (item is CosString) {
              show(item);
            } else {
              final by = -_num(item) / 1000 * s.size;
              text = s.font?.vertical ?? false
                  ? text.preTranslated(0, by)
                  : text.preTranslated(by * s.scale, 0);
            }
          }
        case 'gs':
          // The graphics state can also set the font.
          final states = cos.resolve(resources['ExtGState']);
          final state = states is CosDictionary && o.isNotEmpty
              ? cos.resolve(states[o[0] is CosName ? _name(o[0]) : ''])
              : null;
          final font = state is CosDictionary
              ? cos.resolve(state['Font'])
              : null;
          if (font is CosArray && font.length > 1) {
            final dict = cos.resolve(font[0]);
            if (dict is CosDictionary) s.font = _load(dict);
            s.size = _num(cos.resolve(font[1]));
          }
          if (state is CosDictionary) _seeThrough(state, s);
        case 'g' || 'rg' || 'k' || 'cs' || 'sc':
          s.pattern = false;
        case 'scn':
          s.pattern = o.isNotEmpty && o.last is CosName;
        case 'BMC':
          marks.add(false);
        case 'BDC':
          final off =
              o.length > 1 && _name(o[0]) == 'OC' && _layerOff(resources, o[1]);
          marks.add(off);
          if (off) hidden++;
        case 'EMC':
          if (marks.isNotEmpty && marks.removeLast()) hidden--;
        case 'm':
          (px, py) = (sx, sy) = (n(0), n(1));
        case 'l':
          path.add((px, py, n(0), n(1)));
          (px, py) = (n(0), n(1));
        case 'c':
          curve(n(0), n(1));
          curve(n(2), n(3));
          curve(n(4), n(5));
          (px, py) = (n(4), n(5));
        case 'v' || 'y':
          curve(n(0), n(1));
          curve(n(2), n(3));
          (px, py) = (n(2), n(3));
        case 'h':
          if (px != sx || py != sy) path.add((px, py, sx, sy));
          (px, py) = (sx, sy);
        case 're':
          boxes.add((n(0), n(1), n(2), n(3)));
          (px, py) = (sx, sy) = (n(0), n(1));
        case 's' || 'b' || 'b*':
          path.add((px, py, sx, sy));
          paint(stroke: true, fill: op.operator != 's');
        case 'S':
          paint(stroke: true, fill: false);
        case 'B' || 'B*':
          paint(stroke: true, fill: true);
        case 'f' || 'F' || 'f*':
          paint(stroke: false, fill: true);
        case 'W' || 'W*':
          clips = true;
        case 'n':
          end();
        case 'BI':
          // It can have holes: it hides nothing here.
          if (hidden == 0) _picture(s, solid: false);
        case 'sh':
          if (hidden == 0) {
            _out.hasPicture = true;
            _into(_box, s);
          }
        case 'Do':
          if (hidden > 0 || o.isEmpty) break;
          final objects = cos.resolve(resources['XObject']);
          final x = objects is CosDictionary
              ? cos.resolve(objects[_name(o[0])])
              : null;
          if (x is! CosStream) {
            _out.cut = true;
            break;
          }
          final layer = x.dictionary['OC'];
          if (layer != null && _layerOff(resources, layer)) break;
          if (_name(cos.resolve(x.dictionary['Subtype'])) != 'Form') {
            final d = x.dictionary;
            final holes = cos.resolve(d['ImageMask']);
            _picture(
              s,
              solid:
                  !(holes is CosBoolean && holes.value) &&
                  cos.resolve(d['SMask']) is! CosStream &&
                  cos.resolve(d['Mask']) is CosNull,
            );
            break;
          }
          if (depth >= _maxDepth) throw const PageTooLarge();
          final own = cos.resolve(x.dictionary['Resources']);
          final matrix = cos.resolve(x.dictionary['Matrix']);
          final inner = _State.of(s);
          if (matrix is CosArray && matrix.length >= 6) {
            inner.ctm = PdfMatrix.row([
              for (final v in matrix.items.take(6)) _num(cos.resolve(v)),
            ]).concat(s.ctm);
          }
          inner.group = !s.opaque;
          inner.strength = 1;
          inner.blends = inner.masked = inner.pattern = false;
          final box = cos.resolve(x.dictionary['BBox']);
          if (box is CosArray && box.length >= 4) {
            final b = [for (final v in box.items.take(4)) _num(cos.resolve(v))];
            _clip([], [(b[0], b[1], b[2] - b[0], b[3] - b[1])], null, inner);
          }
          _walk(
            _checked.add(x) ? _unpacked(x) : unpack(cos, x),
            own is CosDictionary ? own : resources,
            inner,
            depth + 1,
          );
      }
    }
  }

  static double _num(CosObject? o) => switch (o) {
    CosInteger(:final value) => value.toDouble(),
    CosReal(:final value) => value,
    _ => 0,
  };

  static String _name(CosObject? o) => o is CosName ? o.value : '';

  PdfFont? _font(CosDictionary resources, String name) {
    final fonts = cos.resolve(resources['Font']);
    final dict = fonts is CosDictionary ? cos.resolve(fonts[name]) : null;
    return dict is CosDictionary ? _load(dict) : null;
  }

  PdfFont _load(CosDictionary dict) => _fonts[dict] ??= PdfFont(cos, dict);

  /// Notes the characters of [bytes] and returns the matrix after them.
  PdfMatrix _show(
    Uint8List bytes,
    _State s,
    PdfMatrix text, {
    required bool hidden,
  }) {
    final font = s.font;
    if (font == null) {
      // Text without a font: something is shown, but nobody knows what.
      if (bytes.isNotEmpty && !hidden && s.mode % 4 != 3) {
        final m = text.concat(s.ctm);
        _runs.add(_Run(m, [(lostCharacter, 0, 1)], s.clip, vertical: false));
      }
      return text;
    }
    // From 4 on the text also cuts off what follows, in its own shape.
    if (s.mode >= 4) s.clipIsBox = false;
    if (s.mode >= 4) s.nextCut ??= _Cut();
    final seen = !hidden && s.mode != 3;
    final start = PdfMatrix(
      s.size * s.scale,
      0,
      0,
      s.size,
      0,
      s.rise, //
    ).concat(text).concat(s.ctm);
    final out = <(String, double, double)>[];
    var pen = 0.0;
    for (final shape in font.shapes(bytes)) {
      if (++_characters > _maxCharacters) throw const PageTooLarge();
      final step = font.vertical
          ? -s.size + s.charSpace
          : (shape.width * s.size +
                    s.charSpace +
                    (shape.space ? s.wordSpace : 0)) *
                s.scale;
      if (seen) {
        // In units of the start matrix: font sizes.
        final unit = font.vertical ? s.size : s.size * s.scale;
        if (unit != 0) out.add((shape.text, pen / unit, shape.width));
      }
      pen += step;
    }
    if (out.isNotEmpty) {
      final run = _Run(
        start,
        out,
        s.clip,
        vertical: font.vertical,
        cut: s.mode == 7 ? s.nextCut : null,
      );
      _runs.add(run);
      if (s.mode != 7 && s.cut != null) {
        final (_, at, width) = out.last;
        _into(
          run.vertical
              ? _onPage(-0.5, at - 1, 1, 1 - at, start)
              : _onPage(0, 0, at + width, 1, start),
          s,
        );
      }
    }
    return font.vertical
        ? text.preTranslated(0, pen)
        : text.preTranslated(pen, 0);
  }

  /// Notes that [b] is painted, for the letters that cut it off.
  /// [more] is half the width of its line.
  void _into(Box b, _State s, {double more = 0}) {
    final cut = s.cut;
    if (cut == null) return;
    if (cut.painted.length >= _maxRules) return;
    final wide = (
      left: b.left - more,
      bottom: b.bottom - more,
      right: b.right + more,
      top: b.top + more,
    );
    cut.painted.add(_both(wide, s.clip));
  }

  /// Notes a picture: it fills the unit square. One that is not [solid]
  /// has holes.
  void _picture(_State s, {required bool solid}) {
    _out.hasPicture = true;
    final whole = _onPage(0, 0, 1, 1, s.ctm);
    _shape(whole);
    final shown = _both(_both(whole, _box), s.clip);
    _into(whole, s);
    _out.pictures +=
        (shown.right - shown.left) *
        (shown.top - shown.bottom) /
        ((_box.right - _box.left) * (_box.top - _box.bottom));
    if (solid) _hide([(0, 0, 1, 1)], s);
  }

  /// The box around the box [x], [y], [w], [h] of [m] on the page.
  static Box _onPage(double x, double y, double w, double h, PdfMatrix m) {
    final (ax, ay) = m.apply(x, y);
    final (bx, by) = m.apply(x + w, y + h);
    final (cx, cy) = m.apply(x + w, y);
    final (dx, dy) = m.apply(x, y + h);
    return (
      left: [ax, bx, cx, dx].reduce(math.min),
      bottom: [ay, by, cy, dy].reduce(math.min),
      right: [ax, bx, cx, dx].reduce(math.max),
      top: [ay, by, cy, dy].reduce(math.max),
    );
  }

  /// Whether a point is in [b], [by] from its edges. For text this keeps a
  /// line through it from being a cover.
  static bool _inside(Box b, double x, double y, double by) =>
      x > b.left + by &&
      x < b.right - by &&
      y > b.bottom + by &&
      y < b.top - by;

  /// What [a] and [b] share, or an empty box.
  static Box _both(Box a, Box? b) {
    if (b == null) return a;
    final left = math.max(a.left, b.left);
    final bottom = math.max(a.bottom, b.bottom);
    return (
      left: left,
      bottom: bottom,
      right: math.max(left, math.min(a.right, b.right)),
      top: math.max(bottom, math.min(a.top, b.top)),
    );
  }

  /// The box around a whole path, on the page.
  static Box? _around(
    List<(double, double, double, double)> path,
    List<(double, double, double, double)> boxes,
    Box? round,
    PdfMatrix m,
  ) {
    var out = round;
    for (final (x, y, w, h) in [
      ...boxes,
      for (final (x0, y0, x1, y1) in path) (x0, y0, x1 - x0, y1 - y0),
    ]) {
      final (a, b) = (out, _onPage(x, y, w, h, m));
      out = a == null
          ? b
          : (
              left: math.min(a.left, b.left),
              bottom: math.min(a.bottom, b.bottom),
              right: math.max(a.right, b.right),
              top: math.max(a.top, b.top),
            );
    }
    return out;
  }

  /// Cuts off what follows outside a path. For other shapes than one box,
  /// the box around them: rather too much text than too little.
  void _clip(
    List<(double, double, double, double)> path,
    List<(double, double, double, double)> boxes,
    Box? round,
    _State s,
  ) {
    final b = _around(path, boxes, round, s.ctm);
    if (b == null) return;
    s.clip = _both(b, s.clip);
    s.clipIsBox =
        s.clipIsBox &&
        round == null &&
        _straight(s.ctm) &&
        (path.isEmpty ? boxes.length == 1 : boxes.isEmpty) &&
        (path.isEmpty || _boxOf(path) != null);
  }

  /// Whether boxes stay boxes along the edges of the page.
  static bool _straight(PdfMatrix m) =>
      m.b.abs() + m.c.abs() < 0.001 * (m.a.abs() + m.d.abs()) ||
      m.a.abs() + m.d.abs() < 0.001 * (m.b.abs() + m.c.abs());

  /// Notes the boxes of a filled path. A box in a box can be a frame, which
  /// hides nothing.
  void _cover(
    List<(double, double, double, double)> path,
    List<(double, double, double, double)> boxes,
    _State s,
  ) {
    if (path.isNotEmpty) {
      if (boxes.isEmpty) _hide([?_boxOf(path)], s);
      return;
    }
    if (boxes.length > 100) {
      if (s.opaque) {
        final around = _around(path, boxes, null, s.ctm)!;
        _addCover(_both(around, s.clip), sure: false);
      }
      return;
    }
    bool apart(int i, int j) {
      final a = _onPage(
        boxes[i].$1,
        boxes[i].$2,
        boxes[i].$3,
        boxes[i].$4,
        s.ctm,
      );
      final b = _onPage(
        boxes[j].$1,
        boxes[j].$2,
        boxes[j].$3,
        boxes[j].$4,
        s.ctm,
      );
      final c = _both(a, b);
      return c.right - c.left < 0.5 || c.top - c.bottom < 0.5;
    }

    _hide([
      for (var i = 0; i < boxes.length; i++)
        if ([
          for (var j = 0; j < boxes.length; j++)
            if (j != i) apart(i, j),
        ].every((a) => a))
          boxes[i],
    ], s);
  }

  /// Notes that [boxes] hide what was drawn before.
  void _hide(List<(double, double, double, double)> boxes, _State s) {
    if (_runs.isEmpty || !s.opaque || !s.clipIsBox || !_straight(s.ctm)) return;
    for (final (x, y, w, h) in boxes) {
      final b = _both(_onPage(x, y, w, h, s.ctm), s.clip);
      if (b.right - b.left < 2 || b.top - b.bottom < 2) continue;
      _addCover(b, sure: true);
    }
  }

  void _addCover(Box b, {required bool sure}) {
    if (_runs.isEmpty) return;
    if (_covers.length >= _maxRules) {
      // A map can have more; they are not looked at.
      _out.maybeCovered = true;
      return;
    }
    _covers.add((before: _runs.length, box: b, sure: sure));
  }

  /// Notes whether what is drawn with [state] can be seen through.
  void _seeThrough(CosDictionary state, _State s) {
    // Each setting stays until it is set again.
    final strength = cos.resolve(state['ca']);
    if (strength is! CosNull) s.strength = _num(strength);
    final blend = cos.resolve(state['BM']);
    if (blend is! CosNull) {
      final mode = blend is CosArray && blend.length > 0
          ? cos.resolve(blend[0])
          : blend;
      s.blends = !const {'Normal', 'Compatible'}.contains(_name(mode));
    }
    final mask = cos.resolve(state['SMask']);
    if (mask is! CosNull) s.masked = _name(mask) != 'None';
  }

  /// Whether [page] has notes, stamps, marks or filled-in fields on top.
  bool hasNotes(CosDictionary page) {
    final list = cos.resolve(page['Annots']);
    if (list is! CosArray) return false;
    return list.items.take(_maxRules).any((item) {
      final note = cos.resolve(item);
      if (note is! CosDictionary) return false;
      final flags = cos.resolve(note['F']);
      if (flags is CosInteger && flags.value & 2 != 0) return false;
      final parent = cos.resolve(note['Parent']);
      final value = cos.resolve(
        note['V'] ?? (parent is CosDictionary ? parent['V'] : null),
      );
      return switch (_name(cos.resolve(note['Subtype']))) {
        'FreeText' || 'Stamp' || 'Text' || 'Redact' || 'StrikeOut' => true,
        'Square' || 'Circle' || 'Polygon' || 'PolyLine' => true,
        'Line' || 'Ink' || 'Caret' => true,
        'Widget' =>
          value is CosString && value.bytes.isNotEmpty ||
              value is CosName && value.value != 'Off',
        _ => false,
      };
    });
  }

  /// Keeps a drawing about as large as a character.
  void _shape(Box r) {
    if (r.right - r.left > 60 ||
        r.top - r.bottom > 60 ||
        _out.shapes.length >= _maxRules) {
      return;
    }
    _out.shapes.add(r);
  }

  /// Keeps the straight lines of a painted path: strokes along an axis, and
  /// filled boxes so thin that they are lines.
  void _rules(
    List<(double, double, double, double)> path,
    List<(double, double, double, double)> boxes,
    PdfMatrix m, {
    required bool stroke,
    required bool fill,
  }) {
    if (path.length + boxes.length > 0) _out.hasPicture = true;
    void add(double x0, double y0, double x1, double y1) {
      if ((y1 - y0).abs() < 1 && (x1 - x0).abs() >= 1) {
        _out.horizontal.add((
          at: (y0 + y1) / 2,
          from: x0 < x1 ? x0 : x1,
          to: x0 < x1 ? x1 : x0,
        ));
      } else if ((x1 - x0).abs() < 1 && (y1 - y0).abs() >= 1) {
        _out.verticals.add((
          at: (x0 + x1) / 2,
          from: y0 < y1 ? y0 : y1,
          to: y0 < y1 ? y1 : y0,
        ));
      }
      if (_out.horizontal.length + _out.verticals.length > _maxRules) {
        throw const PageTooLarge();
      }
    }

    if (stroke) {
      for (final (x0, y0, x1, y1) in path) {
        final (ax, ay) = m.apply(x0, y0);
        final (bx, by) = m.apply(x1, y1);
        add(ax, ay, bx, by);
      }
    }
    for (final (x, y, w, h) in [...boxes, if (fill && !stroke) ?_boxOf(path)]) {
      final (ax, ay) = m.apply(x, y);
      final (bx, by) = m.apply(x + w, y + h);
      final thin = (bx - ax).abs() < 3 || (by - ay).abs() < 3;
      if (fill && thin) {
        (bx - ax).abs() > (by - ay).abs()
            ? add(ax, (ay + by) / 2, bx, (ay + by) / 2)
            : add((ax + bx) / 2, ay, (ax + bx) / 2, by);
      } else if (stroke) {
        add(ax, ay, bx, ay);
        add(ax, by, bx, by);
        add(ax, ay, ax, by);
        add(bx, ay, bx, by);
      }
    }
  }

  /// The box around [path] if it is one, drawn line by line.
  static (double, double, double, double)? _boxOf(
    List<(double, double, double, double)> path,
  ) {
    if (path.length < 3 || path.length > 5) return null;
    var (x0, y0, x1, y1) = (path[0].$1, path[0].$2, path[0].$1, path[0].$2);
    for (final (i, (ax, ay, bx, by)) in path.indexed) {
      if (ax != bx && ay != by) return null;
      // One line after the other, not several apart.
      if (i > 0 && (ax != path[i - 1].$3 || ay != path[i - 1].$4)) return null;
      for (final (x, y) in [(ax, ay), (bx, by)]) {
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
    }
    for (final (x, y, _, _) in path) {
      if (x != x0 && x != x1 || y != y0 && y != y1) return null;
    }
    return (x0, y0, x1 - x0, y1 - y0);
  }

  /// Turns the page so that most of its text runs from left to right:
  /// wide tables are often drawn sideways.
  void _turn() {
    final count = [0, 0, 0, 0];
    for (final r in _runs) {
      if (r.quarter case final q?) count[q] += r.shapes.length;
    }
    var main = 0;
    for (var q = 1; q < 4; q++) {
      if (count[q] > count[main]) main = q;
    }
    (double, double) turn(double x, double y) => switch (main) {
      0 => (x, y),
      1 => (y, -x),
      2 => (-x, -y),
      _ => (-y, x),
    };
    final (_, y0) = turn(_box.left, _box.bottom);
    final (_, y1) = turn(_box.right, _box.top);
    _out
      ..bottom = math.min(y0, y1)
      ..top = math.max(y0, y1);
    // The first box drawn after the run.
    var next = 0;
    for (final (i, r) in _runs.indexed) {
      while (next < _covers.length && _covers[next].before <= i) {
        next++;
      }
      final side = StringBuffer();
      for (final (text, at, width) in r.shapes) {
        final (px, py) = r.vertical ? r.m.apply(0, at) : r.m.apply(at, 0);
        if (px < _box.left - 1 ||
            px > _box.right + 1 ||
            py < _box.bottom - 1 ||
            py > _box.top + 1) {
          continue;
        }
        if (text.trim().isNotEmpty) {
          final (x, y) = r.middle(px, py, width);
          final clip = r.clip;
          final cut = r.cut;
          var hidden =
              clip != null && !_inside(clip, x, y, -1) ||
              cut != null && !cut.painted.any((b) => _inside(b, x, y, -0.5));
          for (var c = next; c < _covers.length && !hidden; c++) {
            if (!_inside(_covers[c].box, x, y, 0.2 * r.size)) continue;
            _covers[c].sure ? hidden = true : _out.maybeCovered = true;
          }
          if (hidden) {
            _out.covered = true;
            continue;
          }
        }
        if (r.quarter != main) {
          side.write(text);
          continue;
        }
        final (x, y) = turn(px, py);
        _out.glyphs.add(
          Glyph(
            text,
            x,
            y,
            width * r.along,
            r.size,
            vertical: r.vertical,
            run: i,
          ),
        );
      }
      if (side.toString().trim().isNotEmpty) _out.turned.add('$side'.trim());
    }
    if (main == 0) return;
    final shapes = [..._out.shapes];
    _out.shapes.clear();
    for (final r in shapes) {
      final (ax, ay) = turn(r.left, r.bottom);
      final (bx, by) = turn(r.right, r.top);
      _out.shapes.add(_boxAround(ax, ay, bx, by));
    }
    final (h, v) = ([..._out.horizontal], [..._out.verticals]);
    _out.horizontal.clear();
    _out.verticals.clear();
    void put(double x0, double y0, double x1, double y1) {
      final (ax, ay) = turn(x0, y0);
      final (bx, by) = turn(x1, y1);
      if ((ay - by).abs() < (ax - bx).abs()) {
        _out.horizontal.add((
          at: ay,
          from: ax < bx ? ax : bx,
          to: ax < bx ? bx : ax,
        ));
      } else {
        _out.verticals.add((
          at: ax,
          from: ay < by ? ay : by,
          to: ay < by ? by : ay,
        ));
      }
    }

    for (final r in h) {
      put(r.from, r.at, r.to, r.at);
    }
    for (final r in v) {
      put(r.at, r.from, r.at, r.to);
    }
  }

  // Layers ("optional content") that are switched off.

  CosDictionary? _layerConfig() {
    final all = cos.resolve(cos.catalog['OCProperties']);
    final config = all is CosDictionary ? cos.resolve(all['D']) : null;
    return config is CosDictionary ? config : null;
  }

  Set<CosReference> _layerList(String key) {
    final list = cos.resolve(_layerConfig()?[key]);
    return {if (list is CosArray) ...list.items.whereType<CosReference>()};
  }

  Set<CosReference> _layersOff() => _layerList('OFF');

  bool _layerDefault() =>
      _name(cos.resolve(_layerConfig()?['BaseState'])) == 'OFF';

  bool _layerOff(CosDictionary resources, CosObject layer) {
    var o = layer;
    if (o is CosName) {
      final properties = cos.resolve(resources['Properties']);
      final p = properties is CosDictionary ? properties[o.value] : null;
      if (p == null) return false;
      o = p;
    }
    bool off(CosObject ref) =>
        ref is CosReference &&
        (_hiddenLayers.contains(ref) ||
            _layersHidden && !_shownLayers.contains(ref));
    final dict = cos.resolve(o);
    if (dict is! CosDictionary || _name(cos.resolve(dict['Type'])) != 'OCMD') {
      return off(o);
    }
    // A choice between several layers.
    final groups = cos.resolve(dict['OCGs']);
    final refs = groups is CosArray ? groups.items : [?dict['OCGs']];
    if (refs.isEmpty) return false;
    return switch (_name(cos.resolve(dict['P']))) {
      'AllOn' => refs.any(off),
      'AnyOff' => !refs.any(off),
      'AllOff' => !refs.every(off),
      _ => refs.every(off),
    };
  }
}

/// Text drawn with one command: each shape with its place along the line
/// and its width, both in font sizes.
class _Run {
  _Run(this.m, this.shapes, this.clip, {required this.vertical, this.cut});

  final PdfMatrix m;
  final List<(String, double, double)> shapes;
  final bool vertical;

  /// For letters that are not drawn themselves.
  final _Cut? cut;

  /// What is outside is cut off.
  final Box? clip;

  /// The middle of the shape at [x], [y] on the page.
  (double, double) middle(double x, double y, double width) {
    final (right, up) = vertical ? (0.0, -0.5) : (width / 2, 0.35);
    final PdfMatrix(:a, :b) = m;
    return (
      x + a * right - b / along * size * up,
      y + b * right + a / along * size * up,
    );
  }

  /// The length of one font size along the line, on the page.
  late final double along = PdfMatrix(m.a, m.b, -m.b, m.a, 0, 0).scaleFactor;

  /// The font size on the page.
  late final double size = PdfMatrix(m.d, -m.c, m.c, m.d, 0, 0).scaleFactor;

  /// Its direction in quarter turns against the clock, or null.
  late final int? quarter = () {
    final (a, b) = (m.a, m.b);
    if (b.abs() < 0.02 * a.abs()) return a > 0 ? 0 : 2;
    if (a.abs() < 0.02 * b.abs()) return b > 0 ? 1 : 3;
    return null;
  }();
}
