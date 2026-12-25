import 'package:flutter/material.dart';

import 'app.dart';
import 'app/dependency_injection.dart';

void main() => runApp(MidadApp(dependencies: MidadDependencies.create()));
