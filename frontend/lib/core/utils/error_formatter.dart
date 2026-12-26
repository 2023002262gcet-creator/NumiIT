import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

/// Structured, UI-ready error representation that never leaks raw exception
/// dumps (`DioException`, `SocketException`, stack traces, or server IPs/ports).
class FormattedError {
  const FormattedError({
    required this.title,
    required this.message,
    this.codeLabel,
    this.icon = Icons.error_outline_rounded,
    this.isWarning = false,
  });

  final String title;
  final String message;
  final String? codeLabel;
  final IconData icon;
  final bool isWarning;

  /// Concise single-line string suitable for SnackBars or inline error banners.
  String toInlineMessage() => message;
}

class AppErrorFormatter {
  AppErrorFormatter._();

  static FormattedError format(
    Object error, {
    required bool isAdmin,
    String? action,
  }) {
    final target = (action != null && action.isNotEmpty) ? ' while trying to $action' : '';

    if (error is DioException) {
      final status = error.response?.statusCode;
      final serverDetail = _extractServerDetail(error.response?.data);

      // Network / offline / DNS / connection refused
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.unknown && _looksLikeNetworkError(error)) {
        if (isAdmin) {
          return FormattedError(
            title: 'Server Unreachable',
            message:
                'Could not reach the backend API$target. Check your internet connection, '
                'confirm the server container is running, and verify the Server Address in Settings.',
            codeLabel: 'Connection Error',
            icon: Icons.cloud_off_rounded,
            isWarning: true,
          );
        }
        return const FormattedError(
          title: 'Service Unavailable',
          message:
              'We could not connect right now. Please check your internet connection and try again.',
          icon: Icons.wifi_off_rounded,
          isWarning: true,
        );
      }

      // Timeouts
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        if (isAdmin) {
          return FormattedError(
            title: 'Request Timed Out',
            message:
                'The backend did not respond in time$target. It may be restarting or busy '
                'processing an ML scan. Wait a moment and tap Retry.',
            codeLabel: 'Timeout',
            icon: Icons.hourglass_bottom_rounded,
            isWarning: true,
          );
        }
        return const FormattedError(
          title: 'Taking Too Long',
          message: 'The request timed out. Please try again in a moment.',
          icon: Icons.schedule_rounded,
          isWarning: true,
        );
      }

      // Auth / RBAC
      if (status == 401 || status == 403) {
        if (isAdmin) {
          return FormattedError(
            title: 'Access Denied',
            message: serverDetail ??
                'Your admin session expired or does not have permission$target. '
                    'Please sign out and sign back in.',
            codeLabel: 'HTTP $status',
            icon: Icons.lock_outline_rounded,
          );
        }
        return FormattedError(
          title: status == 401 ? 'Session Expired' : 'Not Allowed',
          message: status == 401
              ? 'Please sign in again to continue.'
              : 'You do not have access to perform this action.',
          icon: Icons.lock_outline_rounded,
        );
      }

      // Not found
      if (status == 404) {
        if (isAdmin) {
          return FormattedError(
            title: 'Resource Not Found',
            message: serverDetail ?? 'The requested endpoint or record could not be found$target.',
            codeLabel: 'HTTP 404',
            icon: Icons.search_off_rounded,
            isWarning: true,
          );
        }
        return const FormattedError(
          title: 'Not Found',
          message: 'This item is no longer available.',
          icon: Icons.search_off_rounded,
          isWarning: true,
        );
      }

      // Payload too large
      if (status == 413) {
        return FormattedError(
          title: 'File Too Large',
          message: 'Please select a smaller image (under 15 MB) and try again.',
          codeLabel: isAdmin ? 'HTTP 413' : null,
          icon: Icons.photo_size_select_large_rounded,
          isWarning: true,
        );
      }

      // Rate limited
      if (status == 429) {
        return FormattedError(
          title: 'Too Many Requests',
          message: isAdmin
              ? 'Rate limit reached$target. Wait a short while before retrying.'
              : 'Too many attempts. Please wait a moment and try again.',
          codeLabel: isAdmin ? 'HTTP 429' : null,
          icon: Icons.speed_rounded,
          isWarning: true,
        );
      }

      // Validation / bad request
      if (status == 400 || status == 422) {
        return FormattedError(
          title: isAdmin ? 'Invalid Request' : 'Could Not Process',
          message: serverDetail ??
              (isAdmin
                  ? 'The server rejected the request parameters$target.'
                  : 'Please check your input and try again.'),
          codeLabel: isAdmin ? 'HTTP $status' : null,
          icon: Icons.info_outline_rounded,
          isWarning: true,
        );
      }

      // Server 5xx errors
      if (status != null && status >= 500) {
        if (isAdmin) {
          return FormattedError(
            title: 'Backend Server Error',
            message: serverDetail ??
                'The server encountered an internal error$target. Check backend container logs and retry.',
            codeLabel: 'HTTP $status',
            icon: Icons.dns_rounded,
          );
        }
        return const FormattedError(
          title: 'Service Unavailable',
          message: 'Something went wrong on our side. Please try again shortly.',
          icon: Icons.cloud_off_rounded,
        );
      }
    }

    // Fallback for non-Dio exceptions (e.g. camera, picker, unexpected errors)
    final lower = error.toString().toLowerCase();
    if (_looksLikeNetworkString(lower)) {
      return isAdmin
          ? FormattedError(
              title: 'Server Unreachable',
              message:
                  'Could not reach the backend API$target. Check network connectivity and server status.',
              codeLabel: 'Connection Error',
              icon: Icons.cloud_off_rounded,
              isWarning: true,
            )
          : const FormattedError(
              title: 'Service Unavailable',
              message: 'Please check your internet connection and try again.',
              icon: Icons.wifi_off_rounded,
              isWarning: true,
            );
    }

    return isAdmin
        ? FormattedError(
            title: 'Operation Failed',
            message: 'An unexpected error occurred$target. Please retry or check server logs.',
            codeLabel: 'Unexpected Error',
            icon: Icons.error_outline_rounded,
          )
        : const FormattedError(
            title: 'Something Went Wrong',
            message: 'We could not finish that right now. Please try again.',
            icon: Icons.error_outline_rounded,
          );
  }

  static String snackBarMessage(
    Object error, {
    required bool isAdmin,
    String? action,
  }) =>
      format(error, isAdmin: isAdmin, action: action).toInlineMessage();

  static bool _looksLikeNetworkError(DioException e) {
    final msg = '${e.message ?? ''} ${e.error ?? ''}'.toLowerCase();
    return _looksLikeNetworkString(msg);
  }

  static bool _looksLikeNetworkString(String lower) {
    return lower.contains('socketexception') ||
        lower.contains('connection failed') ||
        lower.contains('network is unreachable') ||
        lower.contains('connection refused') ||
        lower.contains('failed host lookup') ||
        lower.contains('software caused connection abort');
  }

  static String? _extractServerDetail(dynamic data) {
    if (data is Map) {
      final detail = data['detail'];
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        final msg = detail.first['msg']?.toString().trim();
        if (msg != null && msg.isNotEmpty && msg.length <= 160) return msg;
      } else if (detail != null) {
        final s = detail.toString().trim();
        if (s.isNotEmpty && s.length <= 160) return s;
      }
      final msg = data['message']?.toString().trim();
      if (msg != null && msg.isNotEmpty && msg.length <= 160) return msg;
    }
    return null;
  }
}
