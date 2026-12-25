/// Tools for publishers: turn your own web pages into a Lychnion guide.
library;

export 'package:lychnion_guide/lychnion_guide.dart'
    show
        GuideProblem,
        GuideSummary,
        checkGuide,
        groupsShape,
        languageCode,
        nameShape,
        noticeShape,
        regionCode,
        suggestionsShape,
        synonymsShape;

export 'src/build.dart';
export 'src/draft.dart';
export 'src/extract.dart';
export 'src/fetch.dart';
export 'src/limited.dart' show Stopped, WorkStopped;
export 'src/pdf.dart' show PdfLimits, PdfPageText, PdfProblem, PdfText, readPdf;
export 'src/rules.dart' show outsideMain, RuledPage, SiteRules, ruledPassages;
