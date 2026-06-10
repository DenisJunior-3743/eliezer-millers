import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeCubit extends Cubit<bool> {
  // state: true = dark mode
  ThemeCubit() : super(false) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    emit(prefs.getBool('dark_mode') ?? false);
  }

  Future<void> toggle() async {
    final prefs = await SharedPreferences.getInstance();
    final newVal = !state;
    await prefs.setBool('dark_mode', newVal);
    emit(newVal);
  }
}