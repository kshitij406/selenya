// Opens the design test screen instead of the app:
//   flutter run -t lib/gallery_main.dart
// The app never imports this, so no real build contains it.
import 'package:material_ui/material_ui.dart';

import 'ui/design/gallery.dart';

void main() => runApp(const GalleryApp());
