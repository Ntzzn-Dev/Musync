import 'package:flutter/material.dart';

abstract class PopupModule<T> {
  Widget build(BuildContext context, {required bool hasError});

  T get value;

  bool validate() => true;

  Future<bool> validateAsync() async => validate();

  String? get errorMessage => null;

}
