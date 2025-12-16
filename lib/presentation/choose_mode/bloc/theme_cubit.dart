import 'package:flutter/material.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

class ThemeCubit extends HydratedCubit<ThemeMode> {
  ThemeCubit() : super(ThemeMode.system);

  void setLight() => emit(ThemeMode.light);
  void setDark() => emit(ThemeMode.dark);

  void updateTheme(ThemeMode themeMode) => emit(themeMode);
  // @override
  // ThemeMode? fromJson(Map<String, dynamic> json) {
  //   return ThemeMode.values[json['theme'] as int];
  // }

  // @override
  // Map<String, dynamic>? toJson(ThemeMode state) {
  //   return {'theme': state.index};
  // }
  @override
  Map<String, dynamic>? toJson(ThemeMode state) => {'mode': state.name};
  @override
  ThemeMode? fromJson(Map<String, dynamic> json) =>
      ThemeMode.values.firstWhere((m) => m.name == json['mode'],
          orElse: () => ThemeMode.system);
}
