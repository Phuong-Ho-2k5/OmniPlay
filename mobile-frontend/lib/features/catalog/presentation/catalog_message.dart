import '../../../core/network/api_exception.dart';

bool isUnavailableApiError(Object error) {
  if (error is! ApiException) return false;
  return error.code == 'CONTENT_UNAVAILABLE' ||
      error.code == 'MEDIA_UNAVAILABLE' ||
      error.code == 'MEDIA_FILE_MISSING' ||
      error.statusCode == 404 ||
      error.statusCode == 410;
}

String catalogErrorMessage(Object error) {
  if (error is ApiException) {
    if (error.code == 'MEDIA_FILE_MISSING') {
      return 'Tệp media tạm thời không sẵn sàng trên máy chủ.';
    }
    if (isUnavailableApiError(error)) {
      return 'Nội dung không còn khả dụng.';
    }
    if (error.kind == ApiFailureKind.timeout) {
      return 'Kết nối quá thời gian chờ. Vui lòng thử lại.';
    }
    if (error.kind == ApiFailureKind.network) {
      return 'Không thể kết nối đến máy chủ. Vui lòng kiểm tra mạng và thử lại.';
    }
    if (error.code == 'QUEST_NOT_COMPLETED') {
      return 'Nhiệm vụ chưa hoàn thành để nhận thưởng.';
    }
    if (error.code == 'QUEST_EXPIRED') {
      return 'Nhiệm vụ đã hết hạn do sang ngày mới.';
    }
    if (error.code == 'VALIDATION_ERROR') {
      return error.fieldErrors.isEmpty
          ? 'Dữ liệu chưa hợp lệ. Vui lòng kiểm tra lại.'
          : error.fieldErrors.values.join('\n');
    }
    if (error.kind == ApiFailureKind.invalidResponse) {
      return 'Dữ liệu từ máy chủ không hợp lệ. Vui lòng thử lại.';
    }
    if (error.statusCode == 401) return 'Phiên đăng nhập không còn hợp lệ.';
  }
  return 'Không thể tải dữ liệu. Vui lòng thử lại.';
}
