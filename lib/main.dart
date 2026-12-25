import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'ui/home_page.dart';
import 'ui/painters.dart';

void main() => runApp(ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            colorSchemeSeed: ink,
            scaffoldBackgroundColor: const Color(0xFFEEF0E6)),
        home: const HomePage(),
      ),
    ));
