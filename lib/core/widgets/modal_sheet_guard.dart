import 'package:flutter/material.dart';

/// Prevents stacking the same modal sheet from rapid taps.
abstract final class ModalSheetGuard {
  static final _open = <Object>{};

  static Future<T?> showOnce<T>({
    required Object key,
    required Future<T?> Function() open,
  }) async {
    if (!_open.add(key)) return null;
    try {
      return await open();
    } finally {
      _open.remove(key);
    }
  }

  static Future<T?> showModalOnce<T>({
    required BuildContext context,
    required Object key,
    required WidgetBuilder builder,
    bool isScrollControlled = false,
    bool useSafeArea = false,
  }) {
    return showOnce<T>(
      key: key,
      open: () => showModalBottomSheet<T>(
        context: context,
        isScrollControlled: isScrollControlled,
        useSafeArea: useSafeArea,
        builder: builder,
      ),
    );
  }
}
