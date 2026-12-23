// The icon set. Solid shapes on a 24 grid with round corners and one detail
// cut out of them. Everyday controls are plain round strokes.
import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

/// SVG path data of one icon.
class Glyph {
  const Glyph({
    this.fill = '',
    this.stroke = '',
    this.cut = '',
    this.strokeWidth = 2.1,
  });
  const Glyph.line(this.stroke, this.strokeWidth) : fill = '', cut = '';

  /// A mood: the round head with [cut] as its face.
  const Glyph.face(this.cut) : fill = _disc, stroke = '', strokeWidth = 2.1;

  final String fill;
  final String stroke;
  final double strokeWidth;

  /// Taken out of the shape, so it shows whatever is behind the icon.
  final String cut;
}

const _disc = 'M12 2.5a9.5 9.5 0 1 0 .01 19A9.5 9.5 0 0 0 12 2.5z';
const _drop =
    'M12 2.2c3.9 4.7 6.9 8.3 6.9 12.1a6.9 6.9 0 0 1-13.8 0C5.1 10.5 8.1 6.9 12 2.2z';
const _head =
    'M8.3 21.5v-3.4H7a2.3 2.3 0 0 1-2.3-2.3v-2.1L2.9 12.1l1.7-2.6A8 8 0 1 1 17.4 16v5.5z';
const _moon = 'M19.5 15.3A8.5 8.5 0 1 1 9.3 4.2a7 7 0 0 0 10.2 11.1z';
const _heart =
    'M12 20.8C6 16.8 2.5 13.2 2.5 8.9A5 5 0 0 1 12 6.7a5 5 0 0 1 9.5 2.2c0 4.3-3.5 7.9-9.5 11.9z';
const _stomach =
    'M9 2.5v4c0 2-1 3-3 4.5C4 12.6 3.5 15 4.5 17.5 6 21 10 22 14 20.5c4.5-1.7 7-6 6.5-10C20 7 17 5.5 14.5 7c-.9.5-1.5 0-1.5-1V2.5z';

abstract final class Glyphs {
  // Controls and places.
  static const summary = Glyph.line(
    'M12 1.8v4.6M12 17.6v4.6M1.8 12h4.6M17.6 12h4.6M4.8 4.8L8 8M16 16l3.2 3.2M4.8 19.2L8 16M16 8l3.2-3.2',
    3.4,
  );
  static const calendar = Glyph.line(
    'M6 5h12a2.5 2.5 0 0 1 2.5 2.5v10A2.5 2.5 0 0 1 18 20H6a2.5 2.5 0 0 1-2.5-2.5v-10A2.5 2.5 0 0 1 6 5zM3.5 10h17M8 2.5V6M16 2.5V6',
    2.3,
  );
  static const cycles = Glyph.line('M4.5 14v5M12 5v14M19.5 10v9', 4.4);
  static const plus = Glyph.line('M12 4.5v15M4.5 12h15', 2.8);
  static const minus = Glyph.line('M5 12h14', 3);
  static const close = Glyph.line('M4 4l16 16M20 4L4 20', 3.2);
  static const check = Glyph.line('M4.5 12.5l5 5 10-11', 3);
  static const back = Glyph.line('M15 5l-7 7 7 7', 3);
  static const next = Glyph.line('M9 5l7 7-7 7', 3);

  /// Opens a web page or another app.
  static const outside = Glyph.line('M8 5h11v11M19 5L5.5 18.5', 3);
  static const down = Glyph.line('M5 9l7 7 7-7', 3);
  static const settings = Glyph.line(
    'M3 7.5h7M17 7.5h4M3 16.5h4M14 16.5h7M13.5 4.5a3 3 0 1 0 .01 6 3 3 0 0 0-.01-6M10.5 13.5a3 3 0 1 0 .01 6 3 3 0 0 0-.01-6',
    2.3,
  );
  static const search = Glyph.line(
    'M10.5 4a6.5 6.5 0 1 0 .01 13a6.5 6.5 0 0 0-.01-13M15.5 15.5l5 5',
    2.6,
  );
  static const export = Glyph.line(
    'M12 15V3.5M7.5 8L12 3.5 16.5 8M4.5 14v4a2.5 2.5 0 0 0 2.5 2.5h10a2.5 2.5 0 0 0 2.5-2.5v-4',
    2.5,
  );
  static const graphs = Glyph.line('M3.5 17l5.5-6 4 3.5 7.5-9', 3);
  static const share = Glyph(
    fill: 'M17.5 2.3a3.5 3.5 0 1 0 .01 7a3.5 3.5 0 0 0-.01-7zM6.5 8.5a3.5 3.5 0 1 0 .01 7a3.5 3.5 0 0 0-.01-7zM17.5 14.7a3.5 3.5 0 1 0 .01 7a3.5 3.5 0 0 0-.01-7z',
    stroke: 'M6.5 12l11-6.2M6.5 12l11 6.2',
  );
  static const lock = Glyph(
    fill: 'M6.5 10h11a2.5 2.5 0 0 1 2.5 2.5v6.5a2.5 2.5 0 0 1-2.5 2.5h-11a2.5 2.5 0 0 1-2.5-2.5v-6.5a2.5 2.5 0 0 1 2.5-2.5z',
    stroke: 'M8 10V7.5a4 4 0 0 1 8 0V10',
    cut: 'M12 14.5v2.5',
  );
  static const privacy = Glyph(
    fill: 'M12 2.2l7.5 2.8v6c0 5-3.2 8.6-7.5 10.8C7.7 19.6 4.5 16 4.5 11V5z',
    cut: 'M8.7 11.8l2.4 2.4 4.3-4.6',
  );
  static const reminder = Glyph(
    fill: 'M12 2.5A6.5 6.5 0 0 1 18.5 9v4.5l2 3.5h-17l2-3.5V9A6.5 6.5 0 0 1 12 2.5zM9.3 18.6h5.4a2.7 2.7 0 0 1-5.4 0z',
    cut: 'M12.8 6a3.3 3.3 0 0 1 2.4 3',
  );
  static const backup = Glyph(
    fill:
        'M7 19.5a5 5 0 0 1-.7-9.95 6 6 0 0 1 11.5-.8A5.4 5.4 0 0 1 17.5 19.5z',
    cut: 'M12 16.5v-5.5M9.5 13l2.5-2.5 2.5 2.5',
  );
  static const report = Glyph(
    fill: 'M7 2.5h6.5l6 6v10.5a2.5 2.5 0 0 1-2.5 2.5H7a2.5 2.5 0 0 1-2.5-2.5V5A2.5 2.5 0 0 1 7 2.5z',
    cut: 'M8.5 12.5h7M8.5 16.5h4',
  );
  static const delete = Glyph(
    fill: 'M5.5 8h13l-1 11.2a2.5 2.5 0 0 1-2.5 2.3h-6a2.5 2.5 0 0 1-2.5-2.3z',
    stroke: 'M4 5.5h16M9.5 3h5',
    cut: 'M10 12v5M14 12v5',
  );
  static const edit = Glyph(
    fill: 'M15.8 3.3a2.6 2.6 0 0 1 3.7 0l1.2 1.2a2.6 2.6 0 0 1 0 3.7L9 19.9l-5.8 1.2L4.1 15z',
    cut: 'M13.3 6.2l4.5 4.5',
  );
  static const info = Glyph(fill: _disc, cut: 'M12 11v5.5M12 7.3h.01');
  static const warning = Glyph(
    fill: 'M10 3.7a2.3 2.3 0 0 1 4 0l7.6 13.5a2.3 2.3 0 0 1-2 3.4H4.4a2.3 2.3 0 0 1-2-3.4z',
    cut: 'M12 9v4.3M12 17h.01',
  );
  static const article = Glyph(
    fill: 'M12 6.5C9.5 4.5 6 4 2.5 4.5V18c3.5-.5 7 0 9.5 2 2.5-2 6-2.5 9.5-2V4.5c-3.5-.5-7 0-9.5 2z',
    cut: 'M12 7.5v11.5',
  );
  static const assistant = Glyph(
    fill: 'M12 3c5.5 0 9.5 3.5 9.5 8s-4 8-9.5 8c-1 0-2-.1-2.9-.4L4 21l1-4.4c-1.6-1.4-2.5-3.4-2.5-5.6 0-4.5 4-8 9.5-8z',
    cut: 'M8 11h.01M12 11h.01M16 11h.01',
  );
  static const partner = Glyph(
    fill: 'M8.5 4a3.7 3.7 0 1 0 .01 7.4A3.7 3.7 0 0 0 8.5 4zM2 20c0-4 2.5-7 6.5-7s6.5 3 6.5 7zM17 6.5a3 3 0 1 0 .01 6a3 3 0 0 0-.01-6zM16.8 20H22c0-3.4-1.8-5.8-5-5.8-.6 0-1.2.1-1.7.3 1 1.5 1.5 3.4 1.5 5.5z',
  );

  static const heart = Glyph(fill: _heart);
  static const phone = Glyph(
    fill: 'M8 2h8a2.5 2.5 0 0 1 2.5 2.5v15A2.5 2.5 0 0 1 16 22H8a2.5 2.5 0 0 1-2.5-2.5v-15A2.5 2.5 0 0 1 8 2z',
    cut: 'M11 18.5h2',
  );
  static const trackers = Glyph(
    fill: 'M4 3h16a1.5 1.5 0 0 1 1.5 1.5v3A1.5 1.5 0 0 1 20 9H4a1.5 1.5 0 0 1-1.5-1.5v-3A1.5 1.5 0 0 1 4 3zM4 15h16a1.5 1.5 0 0 1 1.5 1.5v3A1.5 1.5 0 0 1 20 21H4a1.5 1.5 0 0 1-1.5-1.5v-3A1.5 1.5 0 0 1 4 15z',
    stroke: 'M4 12h16',
  );
  static const help = Glyph(
    fill: _disc,
    cut: 'M9.3 9.3a2.8 2.8 0 1 1 3.9 2.6c-.8.4-1.2.9-1.2 1.7M12 16.9h.01',
  );
  static const done = Glyph(fill: _disc, cut: 'M7.5 12.3l3 3 6-6.3');
  static const bump = Glyph(
    fill: 'M10.8 1.8a2.7 2.7 0 1 0 .01 5.4 2.7 2.7 0 0 0-.01-5.4zM9.6 8.2h2.2c1.5 0 2.4.9 2.7 2.3 2.9.6 4.7 2.6 4.7 5 0 2.5-1.9 4.3-4.7 4.7v2.1H7.8v-7.1c-1.1-1.7-1.5-3.3-1.1-4.7.4-1.5 1.4-2.3 2.9-2.3z',
    cut: 'M14.6 15.2h.01',
  );

  /// Half light, half dark.
  static const appearance = Glyph(
    fill: 'M12 2.5a9.5 9.5 0 0 0 0 19z',
    stroke: 'M12 3.5a8.5 8.5 0 0 1 0 17',
  );

  // Kinds of tracking.
  static const drop = Glyph(fill: _drop);
  static const flow = Glyph(fill: _drop, cut: 'M8.8 15.2a3.7 3.7 0 0 0 2.3 3');
  static const clots = Glyph(
    fill: _drop,
    cut: 'M12 10h.01M9.3 14.5h.01M14.3 13.8h.01M12 17.8h.01',
  );
  static const fertile = Glyph(
    fill: 'M12 8.3a3.7 3.7 0 1 0 .01 7.4 3.7 3.7 0 0 0-.01-7.4',
    stroke: 'M12 3a9 9 0 1 0 .01 18A9 9 0 0 0 12 3',
  );
  static const contraception = Glyph(
    fill: 'M13.3 4.1a4.7 4.7 0 0 1 6.6 6.6l-9.2 9.2a4.7 4.7 0 0 1-6.6-6.6z',
    cut: 'M8.7 8.7l6.6 6.6',
  );
  static const pregnancy = bump;
  static const conceive = Glyph(fill: _heart, cut: 'M12 9v6M9 12h6');
  static const intimacy = Glyph(
    fill: _heart,
    cut: 'M5.8 9a2.2 2.2 0 0 1 2-2.2',
  );
  static const perimenopause = Glyph(
    fill: 'M20.5 3.5c.5 9-3.5 15-10 15-4 0-6.5-2.6-6.5-6 0-6 7-8.5 16.5-9z',
    stroke: 'M3.5 21c.8-1.8 1.8-3.2 3-4.5',
    cut: 'M8 14.5c2.3-2.8 4.7-4.4 7.5-5.5',
  );
  static const test = Glyph(
    fill: 'M9.5 2h5A2.5 2.5 0 0 1 17 4.5v15a2.5 2.5 0 0 1-2.5 2.5h-5A2.5 2.5 0 0 1 7 19.5v-15A2.5 2.5 0 0 1 9.5 2z',
    cut: 'M10.5 7h3M10.5 11h3',
  );
  static const discharge = Glyph(
    fill: _drop,
    cut: 'M8.5 14.3c1.2-1.3 2.3-1.3 3.5 0s2.3 1.3 3.5 0',
  );
  static const temperature = Glyph(
    fill:
        'M12 2a3.3 3.3 0 0 1 3.3 3.3v8a5 5 0 1 1-6.6 0v-8A3.3 3.3 0 0 1 12 2z',
    cut: 'M12 8.5v8.5',
  );
  static const weight = Glyph(
    fill: 'M6 3h12a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3z',
    cut: 'M7 10.5a5.8 5.8 0 0 1 10 0M12 12l1.8-2.8',
  );
  static const water = Glyph(
    fill: 'M5 3h14l-1.6 15.7a2.5 2.5 0 0 1-2.5 2.3H9.1a2.5 2.5 0 0 1-2.5-2.3z',
    cut: 'M7.5 10c1.5-1.3 3-1.3 4.5 0s3 1.3 4.5 0',
  );
  static const sleep = Glyph(
    fill: 'M9 8h8.5A3.5 3.5 0 0 1 21 11.5V16H3v-3h3V11a3 3 0 0 1 3-3z',
    stroke: 'M3 5.5V19M21 15v4',
    cut: 'M10 11.8h3.5',
  );
  static const activity = Glyph.line(
    'M7 6.5v11M17 6.5v11M3 10v4M21 10v4M7 12h10',
    3,
  );
  static const lifestyle = Glyph(
    fill: 'M3.5 7.5H17V14a5.5 5.5 0 0 1-5.5 5.5H9A5.5 5.5 0 0 1 3.5 14z',
    stroke: 'M17 9.5h1.3a2.5 2.5 0 0 1 0 5H17M8 2.5v2M12.5 2.5v2',
    cut: 'M7 11v2.5',
  );
  static const care = Glyph(
    fill: 'M6 3h12a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3z',
    cut: 'M12 7.5v9M7.5 12h9',
  );

  // Body.
  static const cramps = Glyph(
    fill: 'M12 7c3.2 0 4.6 1 4.6 2.8 0 3.6-2.4 4.6-2.4 8V21H9.8v-3.2c0-3.4-2.4-4.4-2.4-8C7.4 8 8.8 7 12 7zM3.9 9.3a2.1 2.1 0 1 0 .01 4.2 2.1 2.1 0 0 0-.01-4.2M20.1 9.3a2.1 2.1 0 1 0 .01 4.2 2.1 2.1 0 0 0-.01-4.2',
    stroke: 'M8.6 8.3C7 4.6 3.3 4.4 2.9 8.5M15.4 8.3c1.6-3.7 5.3-3.9 5.7.2',
    cut: 'M12 10.2v3.3',
  );
  static const headache = Glyph(
    fill: _head,
    cut: 'M13.3 5.3l-2.5 3.9h3.4l-2.5 3.9',
  );
  static const migraine = Glyph(
    fill: _head,
    cut: 'M8 10.3l2-3.3 2 3.3 2-3.3 2 3.3',
  );
  static const tired = Glyph(fill: _moon, stroke: 'M14.8 3.5h5l-5 5.3h5');
  static const bloated = Glyph(
    fill: 'M12 2.3c4.5 0 7.6 3.2 7.6 7.4 0 4.5-3.5 8.1-7.6 8.1s-7.6-3.6-7.6-8.1c0-4.2 3.1-7.4 7.6-7.4zM12 16.8l2.5 3.5h-5z',
    stroke: 'M12 20.5v1.7',
    cut: 'M14.6 6a4.2 4.2 0 0 1 1.9 3.3',
  );
  static const breasts = Glyph(
    fill: 'M9 4C6.5 8.3 1.9 9.8 1.9 14.5a4.9 4.9 0 0 0 9.8 0C11.7 11 9.8 8 9 4zM15 4c2.5 4.3 7.1 5.8 7.1 10.5a4.9 4.9 0 0 1-9.8 0C12.3 11 14.2 8 15 4z',
    cut: 'M6.7 14.7h.01M17.3 14.7h.01',
  );
  static const cravings = Glyph(
    fill: 'M20.8 11.5A9 9 0 1 1 12.5 3.2a3.6 3.6 0 0 0 4.2 4.2 3.6 3.6 0 0 0 4.1 4.1z',
    cut: 'M8.5 9.3h.01M8 15h.01M13 12.8h.01M15.5 17h.01',
  );
  static const spots = Glyph.face(
    'M8.7 10h.01M15.3 10h.01M9.3 15.5c1.7 1 3.7 1 5.4 0M12 5.8h.01M6.3 13.7h.01M17.7 13.7h.01',
  );
  static const nausea = Glyph.face(
    'M7.5 8.5l2.2 1.3M16.5 8.5l-2.2 1.3M7 15.3c1.2-1.5 2.2 1.5 3.4 0s2.2 1.5 3.4 0 2.1-1.3 3.2 0',
  );
  static const backPain = Glyph(
    fill: 'M7 3h10c2 0 3.1 1.5 2.9 3.5L18.5 21h-13L4.1 6.5C3.9 4.5 5 3 7 3z',
    cut: 'M12 6.8h.01M12 10.3h.01M12 13.8h.01M12 17.3h.01',
  );
  static const dizziness = Glyph(
    fill: _disc,
    cut: 'M12.7 12.3a1.7 1.7 0 0 1-3-1.3 3.3 3.3 0 0 1 6.3.3 4.9 4.9 0 0 1-8.5 4.2',
  );
  static const abdominalPain = Glyph(
    fill: 'M6.5 2.5h11c-.8 3-1 5.5.3 8.5s1.7 6.5 1.2 10.5H5c-.5-4-.1-7.5 1.2-10.5s1.1-5.5.3-8.5z',
    cut: 'M13 8.5l-2.3 3.7h2.9l-2.3 3.7',
  );
  static const ovulationPain = Glyph(
    fill:
        'M12 2.2c4 0 7.2 6 7.2 11.2a7.2 7.2 0 0 1-14.4 0C4.8 8.2 8 2.2 12 2.2z',
    cut: 'M13 8.5l-2.3 3.7h2.9l-2.3 3.7',
  );
  static const constipation = Glyph(fill: _stomach, cut: 'M9 14.3h6.5');
  static const diarrhea = Glyph(
    fill: _stomach,
    cut: 'M12.3 10.5v6M9.9 14.3l2.4 2.4 2.4-2.4',
  );
  static const indigestion = Glyph(
    fill: _stomach,
    cut: 'M13.3 10l-2.3 3.5h2.9l-2.3 3.5',
  );
  static const gas = Glyph.line(
    'M3 9h10.5a2.8 2.8 0 1 0-2.7-3.5M3 13.5h15a2.8 2.8 0 1 1-2.7 3.6M3 18h7',
    2.5,
  );
  static const swelling = Glyph(
    fill: 'M12 6.5a5.5 5.5 0 1 0 .01 11a5.5 5.5 0 0 0-.01-11z',
    stroke: 'M3 8.5A9.7 9.7 0 0 1 8.5 3M15.5 3A9.7 9.7 0 0 1 21 8.5M21 15.5a9.7 9.7 0 0 1-5.5 5.5M8.5 21A9.7 9.7 0 0 1 3 15.5',
    cut: 'M12 9.5a2.5 2.5 0 0 1 2.5 2.5',
  );
  static const muscleAches = Glyph(
    fill: 'M4.5 4c1.5-1.5 4-1.4 4.8.2l.7 2.3-2 1.7.8 4c2-1.5 4.4-2.2 6.7-1.7 3.5.7 5.7 3.3 5.7 6 0 3.5-3.7 5-8.7 5-5.5 0-9.3-1.2-9.7-4.7C2.3 13 2.7 7.5 4.5 4z',
    cut: 'M12.5 14.3a4 4 0 0 1 4 1.3',
  );
  static const soreThroat = Glyph(
    fill: _head,
    cut: 'M8.5 13h2.3a2 2 0 0 1 2 2v3.5',
  );
  static const chills = Glyph.line(
    'M12 2.5v19M3.8 7.2l16.4 9.6M20.2 7.2L3.8 16.8M9.3 4.3L12 7l2.7-2.7M9.3 19.7L12 17l2.7 2.7',
    2.2,
  );
  static const frequentUrination = Glyph(
    fill: 'M9 2.5c3.2 3.9 5.7 6.9 5.7 10a5.7 5.7 0 0 1-11.4 0c0-3.1 2.5-6.1 5.7-10zM18 12c1.9 2.3 3.3 4 3.3 5.9a3.3 3.3 0 0 1-6.6 0c0-1.9 1.4-3.6 3.3-5.9z',
    cut: 'M6.5 13a2.7 2.7 0 0 0 1.7 2.2',
  );
  static const painfulUrination = Glyph(
    fill: _drop,
    cut: 'M13 9.5l-2.3 3.5h2.9l-2.3 3.5',
  );
  static const drySkin = Glyph(
    fill: _disc,
    cut: 'M12.5 2.5l-2.5 5 3.8 3.2-3.3 4 2 6.8',
  );
  static const oilySkin = Glyph(
    fill: _disc,
    cut: 'M12 7c2 2.5 3.5 4.3 3.5 6.3a3.5 3.5 0 0 1-7 0C8.5 11.3 10 9.5 12 7z',
  );
  static const hairChanges = Glyph(
    fill: 'M12 2.5c5 0 8.5 3.5 8.5 8.5v10.5H16V13L8 9.5v12H3.5V11c0-5 3.5-8.5 8.5-8.5z',
  );
  static const hotFlashes = Glyph(
    fill: 'M12.5 1.8c.5 4 6.8 6.7 6.8 12.7a7.3 7.3 0 0 1-14.6 0c0-3 1.5-5.2 3.2-6.7.2 1.6.9 2.5 1.9 2.9-.3-3.2.7-6.4 2.7-8.9z',
    cut: 'M12.3 18.7a3.2 3.2 0 0 1-3.3-3.2',
  );
  static const nightSweats = Glyph(
    fill:
        '$_moon'
        'M17.5 2c1.7 2.1 3 3.6 3 5.2a3 3 0 0 1-6 0c0-1.6 1.3-3.1 3-5.2z',
  );
  static const brainFog = Glyph(
    fill: 'M7 14a4.7 4.7 0 0 1-.6-9.35 5.7 5.7 0 0 1 10.9-.1A4.8 4.8 0 0 1 17.5 14z',
    stroke: 'M4.5 17.5h15M8 21h8',
    cut: 'M9 8.3a2.8 2.8 0 0 1 2.5-2',
  );
  static const jointPain = Glyph(
    fill: 'M11 7.3a4.7 4.7 0 1 0 .01 9.4a4.7 4.7 0 0 0-.01-9.4z',
    stroke: 'M7.5 3l2 6M13.5 15l4 6',
    strokeWidth: 4.4,
    cut: 'M11 12h.01',
  );
  static const insomnia = Glyph(
    fill: 'M12 4.8c5 0 8.7 3.9 10.2 7.2-1.5 3.3-5.2 7.2-10.2 7.2S3.3 15.3 1.8 12C3.3 8.7 7 4.8 12 4.8z',
    cut: 'M12 8.9a3.1 3.1 0 1 0 .01 6.2a3.1 3.1 0 0 0-.01-6.2',
  );

  // Moods.
  static const good = Glyph.face(
    'M8.5 9.5h.01M15.5 9.5h.01M7.5 14c2.5 3.6 6.5 3.6 9 0',
  );
  static const calm = Glyph.face(
    'M7 10c.8.8 2.2.8 3 0M14 10c.8.8 2.2.8 3 0M9 15.2c2 .9 4 .9 6 0',
  );
  static const low = Glyph.face(
    'M8.5 10h.01M15.5 10h.01M8.5 16.5c2-2.3 5-2.3 7 0',
  );
  static const irritable = Glyph.face('M7 8.5l3 1.5M17 8.5l-3 1.5M8.5 16h7');
  static const anxious = Glyph.face(
    'M8.5 9.5h.01M15.5 9.5h.01M7.5 16l1.8-1.8 1.8 1.8 1.8-1.8 1.8 1.8 1.8-1.8',
  );
  static const moodSwings = Glyph.face(
    'M8.5 9.5h.01M15.5 9.5h.01M7.5 15c1.5-2.3 3-2.3 4.5 0s3 2.3 4.5 0',
  );
  static const confident = Glyph.face(
    'M6.8 9.3h3.4M13.8 9.3h3.4M9 15.7c2.7.7 4.7 0 6.3-1.7',
  );
  static const sensitive = Glyph.face(
    'M8.5 9.3h.01M15.5 9.3h.01M9.5 16.3c1.6-1.3 3.4-1.3 5 0M16.3 12.6v1.2',
  );
  static const stressed = Glyph.face(
    'M7.3 8l2.5 1.6-2.5 1.6M16.7 8l-2.5 1.6 2.5 1.6M8.5 16.3h7',
  );
  static const apathetic = Glyph.face('M7.3 10h2.4M14.3 10h2.4M8.5 15.5h7');
  static const energetic = Glyph(
    fill: 'M14 1.8L4.8 13.3a.7.7 0 0 0 .5 1.2h5.2L9.5 22.2 19.2 10.7a.7.7 0 0 0-.5-1.2h-5.4z',
  );
  static const lowEnergy = Glyph(
    fill: 'M5 6.5h11.5A2.5 2.5 0 0 1 19 9v6a2.5 2.5 0 0 1-2.5 2.5H5A2.5 2.5 0 0 1 2.5 15V9A2.5 2.5 0 0 1 5 6.5z',
    stroke: 'M21.7 10.8v2.4',
    cut: 'M9.5 12h6',
  );
  static const focused = Glyph(
    fill: _disc,
    cut: 'M12 6.8a5.2 5.2 0 1 0 .01 10.4a5.2 5.2 0 0 0-.01-10.4M12 12h.01',
  );
  static const restless = Glyph.line('M4 5h16M6.5 10h11M9 15h7M11 20h3', 3);

  /// By the names stored in the log.
  static const symptoms = {
    'Cramps': cramps,
    'Headache': headache,
    'Migraine': migraine,
    'Tender breasts': breasts,
    'Bloating': bloated,
    'Acne': spots,
    'Back pain': backPain,
    'Fatigue': tired,
    'Nausea': nausea,
    'Dizziness': dizziness,
    'Cravings': cravings,
    'Abdominal pain': abdominalPain,
    'Ovulation pain': ovulationPain,
    'Constipation': constipation,
    'Diarrhea': diarrhea,
    'Gas': gas,
    'Indigestion': indigestion,
    'Swelling': swelling,
    'Muscle aches': muscleAches,
    'Sore throat': soreThroat,
    'Feverish': temperature,
    'Chills': chills,
    'Frequent urination': frequentUrination,
    'Painful urination': painfulUrination,
    'Dry skin': drySkin,
    'Oily skin': oilySkin,
    'Hair changes': hairChanges,
    'Hot flashes': hotFlashes,
    'Night sweats': nightSweats,
    'Brain fog': brainFog,
    'Joint pain': jointPain,
    'Insomnia': insomnia,
  };
  static const moods = {
    'Calm': calm,
    'Happy': good,
    'Energetic': energetic,
    'Sad': low,
    'Anxious': anxious,
    'Irritable': irritable,
    'Mood swings': moodSwings,
    'Low energy': lowEnergy,
    'Focused': focused,
    'Confident': confident,
    'Sensitive': sensitive,
    'Stressed': stressed,
    'Apathetic': apathetic,
    'Restless': restless,
  };

  /// Everything that is not a symptom or a mood, by a name for the test screen.
  static const others = {
    'Summary': summary,
    'Calendar': calendar,
    'Cycles': cycles,
    'Plus': plus,
    'Minus': minus,
    'Close': close,
    'Check': check,
    'Back': back,
    'Next': next,
    'Down': down,
    'Settings': settings,
    'Search': search,
    'Export': export,
    'Graphs': graphs,
    'Share': share,
    'Lock': lock,
    'Privacy': privacy,
    'Reminder': reminder,
    'Backup': backup,
    'Report': report,
    'Delete': delete,
    'Edit': edit,
    'Info': info,
    'Warning': warning,
    'Article': article,
    'Assistant': assistant,
    'Partner': partner,
    'Flow': flow,
    'Clots': clots,
    'Fertile': fertile,
    'Contraception': contraception,
    'Pregnancy': pregnancy,
    'Conceive': conceive,
    'Intimacy': intimacy,
    'Perimenopause': perimenopause,
    'Test': test,
    'Discharge': discharge,
    'Temperature': temperature,
    'Weight': weight,
    'Water': water,
    'Sleep': sleep,
    'Activity': activity,
    'Lifestyle': lifestyle,
    'Care': care,
  };
}

/// A decorative icon. Label the button or row that holds it.
class GlyphIcon extends StatelessWidget {
  const GlyphIcon(
    this.glyph, {
    super.key,
    this.size = 21,
    this.color,
    this.cutColor,
    this.outline = false,
  });
  final Glyph glyph;
  final double size;

  /// Only its lines: something that can be chosen and is not.
  final bool outline;

  /// Defaults to the surrounding [IconTheme].
  final Color? color;

  /// Paints the detail instead of cutting it out.
  final Color? cutColor;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(
      glyph,
      color ?? IconTheme.of(context).color!,
      cutColor,
      outline: outline,
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color, this.cutColor, {required this.outline});
  final bool outline;
  final Glyph glyph;
  final Color color;
  final Color? cutColor;

  @override
  void paint(Canvas canvas, Size size) => paintGlyph(
    canvas,
    glyph,
    Offset.zero & size,
    color,
    cutColor: cutColor,
    outline: outline,
  );

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.cutColor != cutColor ||
      old.outline != outline;
}

/// Draws [glyph] in [rect], for painters that hold an icon.
void paintGlyph(
  Canvas canvas,
  Glyph glyph,
  Rect rect,
  Color color, {
  Color? cutColor,
  bool outline = false,
}) {
  final punch = glyph.cut.isNotEmpty && cutColor == null;
  Paint line(double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  canvas
    ..save()
    ..translate(rect.left, rect.top)
    ..scale(rect.width / 24);
  if (outline) {
    // Drawn a little smaller, as the line lies half outside the shape.
    canvas
      ..translate(1, 1)
      ..scale(22 / 24);
    final paint = line(1.8)..color = color;
    for (final part in [glyph.fill, glyph.stroke, glyph.cut]) {
      if (part.isNotEmpty) canvas.drawPath(glyphPath(part), paint);
    }
    canvas.restore();
    return;
  }
  if (punch) canvas.saveLayer(const Rect.fromLTWH(-1, -1, 26, 26), Paint());
  if (glyph.fill.isNotEmpty) {
    canvas.drawPath(glyphPath(glyph.fill), Paint()..color = color);
  }
  if (glyph.stroke.isNotEmpty) {
    canvas.drawPath(
      glyphPath(glyph.stroke),
      line(glyph.strokeWidth)..color = color,
    );
  }
  if (glyph.cut.isNotEmpty) {
    final paint = line(2);
    punch ? paint.blendMode = BlendMode.dstOut : paint.color = cutColor!;
    canvas.drawPath(glyphPath(glyph.cut), paint);
  }
  if (punch) canvas.restore();
  canvas.restore();
}

final Map<String, Path> _paths = {};

/// The shape of one part of a [Glyph], on a square of 24.
Path glyphPath(String data) => _paths.putIfAbsent(data, () {
  final proxy = _PathBuilder();
  writeSvgPathDataToPath(data, proxy);
  return proxy.path;
});

class _PathBuilder extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) =>
      path.cubicTo(a, b, c, d, e, f);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}
