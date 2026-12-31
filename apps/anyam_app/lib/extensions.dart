import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_extension_pen/anyam_extension_pen.dart';
import 'package:anyam_extension_looks/anyam_extension_looks.dart';
import 'package:anyam_extension_motion/anyam_extension_motion.dart';
import 'package:anyam_extension_control/anyam_extension_control.dart';
import 'package:anyam_extension_math/anyam_extension_math.dart';
import 'package:anyam_extension_variables/anyam_extension_variables.dart';

BlockRegistry appRegistry() => buildRegistry([
  MotionExtension(),
  ControlExtension(),
  MathExtension(),
  VariablesExtension(),
  LooksExtension(),
  PenExtension(),
]);
