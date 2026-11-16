import 'dart:async';
import 'package:flutter/cupertino.dart';

extension ColoredTextSpan on String {
  TextSpan colored({
    required TextStyle baseStyle,
    required Color color,
  }) {
    return TextSpan(
      text: this,
      style: baseStyle.copyWith(color: color),
    );
  }
}

extension ApiExtension<T> on Future<T> {
  Future<T> throwIfTimeOut({
    Duration? timeout,
    String? timeoutMessage,
  }) {
    final duration = timeout ?? const Duration(seconds: 30);
    return this.timeout(
      duration,
      onTimeout: () => throw TimeoutException(timeoutMessage),
    );
  }
}
