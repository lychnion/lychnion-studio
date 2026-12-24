import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf_cos/pdf_cos.dart';

import 'pdf_font.dart';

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
  });

  final String text;
  final double x;
  final double y;
  final double width;
  final double size;
  final bool vertical;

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
}

/// More than any page people read; a page with more is refused.
const _maxOperations = 3000000;
const _maxCharacters = 200000;
const _maxRules = 20000;
const _maxDepth = 12;

/// A page with more commands, characters or lines than any page people read.
class PageTooLarge implements Exception {
  const PageTooLarge();
}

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
      mode = s.mode;

  PdfMatrix ctm = PdfMatrix.identity;
  PdfFont? font;
  double size = 0;
  double charSpace = 0;
  double wordSpace = 0;
  double scale = 1;
  double leading = 0;
  double rise = 0;
  int mode = 0;
}

/// Reads the pages of [document].
class PageReader {
  PageReader(this.cos);

  final CosDocument cos;

  /// The pages in order, each with what it inherits from the groups it is
  /// in. At most [most] + 1 are collected.
  List<CosDictionary> pages(int most) {
    const inherited = ['Resources', 'MediaBox', 'CropBox'];
    final out = <CosDictionary>[];
    final seen = Set<CosDictionary>.identity();
    final open = <(CosObject?, Map<String, CosObject>)>[
      (cos.catalog['Pages'], const {}),
    ];
    while (open.isNotEmpty && out.length <= most) {
      final (o, above) = open.removeLast();
      final node = cos.resolve(o);
      if (node is! CosDictionary || !seen.add(node)) continue;
      final here = {
        ...above,
        for (final k in inherited)
          if (node[k] case final v? when cos.resolve(v) is! CosNull) k: v,
      };
      final kids = cos.resolve(node['Kids']);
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
  late PageContent _out;
  var _operations = 0;
  var _characters = 0;

  /// Reads one of [pages].
  PageContent read(CosDictionary page) {
    _box = _boxOfPage(page);
    _runs = [];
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
    final out = BytesBuilder(copy: false);
    for (final item in contents is CosArray ? contents.items : [contents]) {
      final part = cos.resolve(item);
      if (part is! CosStream) continue;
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
        const {'FlateDecode', 'Fl'}.contains(_name(only)) &&
        part.rawBytes.isNotEmpty) {
      try {
        inflateZlib(part.rawBytes, strict: true);
      } on Exception {
        _out.cut = true;
      }
    }
    return cos.decodeStreamData(part);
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

    void paint({required bool stroke, required bool fill}) {
      if (hidden == 0) {
        _rules(path, boxes, s.ctm, stroke: stroke, fill: fill);
        if (round case final r?) _shape(r);
      }
      round = null;
      path = [];
      boxes = [];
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
          path.add((px, py, sx, sy));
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
        case 'n':
          round = null;
          path = [];
          boxes = [];
        case 'BI':
          if (hidden == 0) _picture(s.ctm);
        case 'sh':
          if (hidden == 0) _out.hasPicture = true;
        case 'Do':
          if (hidden > 0 || o.isEmpty) break;
          final objects = cos.resolve(resources['XObject']);
          final x = objects is CosDictionary
              ? cos.resolve(objects[_name(o[0])])
              : null;
          if (x is! CosStream) break;
          final layer = x.dictionary['OC'];
          if (layer != null && _layerOff(resources, layer)) break;
          if (_name(cos.resolve(x.dictionary['Subtype'])) != 'Form') {
            _picture(s.ctm);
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
          _walk(
            _checked.add(x) ? _unpacked(x) : cos.decodeStreamData(x),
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
        _runs.add(_Run(m, [(lostCharacter, 0, 1)], vertical: false));
      }
      return text;
    }
    // 3: invisible, 7: only cuts out a shape.
    final seen = !hidden && s.mode != 3 && s.mode != 7;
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
    if (out.isNotEmpty) _runs.add(_Run(start, out, vertical: font.vertical));
    return font.vertical
        ? text.preTranslated(0, pen)
        : text.preTranslated(pen, 0);
  }

  /// Notes a picture: it fills the unit square of [m].
  void _picture(PdfMatrix m) {
    _out.hasPicture = true;
    final (ax, ay) = m.apply(0, 0);
    final (bx, by) = m.apply(1, 1);
    _shape(_boxAround(ax, ay, bx, by));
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
    for (final (ax, ay, bx, by) in path) {
      if (ax != bx && ay != by) return null;
      for (final (x, y) in [(ax, ay), (bx, by)]) {
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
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
    for (final r in _runs) {
      final side = StringBuffer();
      for (final (text, at, width) in r.shapes) {
        final (px, py) = r.vertical ? r.m.apply(0, at) : r.m.apply(at, 0);
        if (px < _box.left - 1 ||
            px > _box.right + 1 ||
            py < _box.bottom - 1 ||
            py > _box.top + 1) {
          continue;
        }
        if (r.quarter != main) {
          side.write(text);
          continue;
        }
        final (x, y) = turn(px, py);
        _out.glyphs.add(
          Glyph(text, x, y, width * r.along, r.size, vertical: r.vertical),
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
  _Run(this.m, this.shapes, {required this.vertical});

  final PdfMatrix m;
  final List<(String, double, double)> shapes;
  final bool vertical;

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
