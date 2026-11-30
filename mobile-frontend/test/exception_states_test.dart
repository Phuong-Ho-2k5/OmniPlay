import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:omniplay_mobile/core/network/api_exception.dart';
import 'package:omniplay_mobile/features/auth/presentation/auth_form_validator.dart';
import 'package:omniplay_mobile/features/catalog/data/catalog_repository.dart';
import 'package:omniplay_mobile/features/catalog/models/catalog_page.dart';
import 'package:omniplay_mobile/features/catalog/models/catalog_query.dart';
import 'package:omniplay_mobile/features/catalog/models/content_detail.dart';
import 'package:omniplay_mobile/features/catalog/models/content_summary.dart';
import 'package:omniplay_mobile/features/catalog/models/content_type.dart';
import 'package:omniplay_mobile/features/catalog/models/genre.dart';
import 'package:omniplay_mobile/features/catalog/presentation/catalog_message.dart';
import 'package:omniplay_mobile/features/catalog/presentation/content_detail_view_model.dart';

class _FakeCatalogRepo implements CatalogRepository {
  Future<ContentDetail> Function(String id, ContentType type)? onDetail;

  @override
  Future<CatalogPage> list(CatalogQuery query) => throw UnimplementedError();

  @override
  Future<List<Genre>> genres() async => const [];

  @override
  Future<ContentDetail> detail({
    required String id,
    required ContentType type,
  }) => onDetail!(id, type);

  @override
  Future<Uint8List> thumbnail(String relativePath) async => Uint8List(0);
}

void main() {
  test('catalogErrorMessage returns friendly Vietnamese and never leaks English transport errors', () {
    const networkErr = ApiException(
      kind: ApiFailureKind.network,
      code: 'NETWORK_ERROR',
      message: 'Unable to connect.',
    );
    const timeoutErr = ApiException(
      kind: ApiFailureKind.timeout,
      code: 'TIMEOUT',
      message: 'Request timed out.',
    );
    const missingFileErr = ApiException(
      kind: ApiFailureKind.http,
      statusCode: 404,
      code: 'MEDIA_FILE_MISSING',
      message: 'File missing',
    );
    const goneErr = ApiException(
      kind: ApiFailureKind.http,
      statusCode: 410,
      code: 'GONE',
      message: 'Gone',
    );

    expect(catalogErrorMessage(networkErr), contains('Không thể kết nối'));
    expect(catalogErrorMessage(timeoutErr), contains('quá thời gian chờ'));
    expect(
      catalogErrorMessage(missingFileErr),
      contains('tạm thời không sẵn sàng'),
    );
    expect(isUnavailableApiError(missingFileErr), isTrue);
    expect(isUnavailableApiError(goneErr), isTrue);
    expect(isUnavailableApiError(networkErr), isFalse);
  });

  test(
    'AuthFormValidator validates email format and avoids technical byte jargon',
    () {
      final invalid = AuthFormValidator.login(
        email: 'khong-hop-le',
        password: '123',
      );
      expect(invalid['email'], isNotNull);
      expect(invalid['password'], isNotNull);
      expect(invalid['password']!.toLowerCase(), isNot(contains('utf-8')));
      expect(invalid['password']!.toLowerCase(), isNot(contains('byte')));

      final valid = AuthFormValidator.register(
        email: 'user@example.com',
        password: 'Password!2026',
        confirmPassword: 'Password!2026',
        displayName: 'Người dùng',
      );
      expect(valid, isEmpty);
    },
  );

  test('ContentDetailViewModel recognizes 404/410 as unavailable and keeps detail on network reload error', () async {
    final repo = _FakeCatalogRepo();
    final loadedDetail = ContentDetail(
      summary: ContentSummary(
        id: '10000000-0000-4000-8000-000000000001',
        type: ContentType.video,
        title: 'Video mẫu',
        description: 'Mô tả',
        thumbnailUrl: null,
        durationSeconds: 30,
        genreIds: const [],
        saved: false,
      ),
      content: null,
    );

    var call = 0;
    repo.onDetail = (id, type) async {
      call++;
      if (call == 1) return loadedDetail;
      if (call == 2) {
        throw const ApiException(
          kind: ApiFailureKind.network,
          code: 'NETWORK_ERROR',
          message: 'Unable to connect.',
        );
      }
      throw const ApiException(
        kind: ApiFailureKind.http,
        statusCode: 410,
        code: 'GONE',
        message: 'Gone',
      );
    };

    final vm = ContentDetailViewModel(repo);
    await vm.load(id: loadedDetail.summary.id, type: ContentType.video);
    expect(vm.state.detail?.summary.title, 'Video mẫu');

    // Reload fails with network error -> preserves existing detail & shows Vietnamese message
    await vm.load(id: loadedDetail.summary.id, type: ContentType.video);
    expect(vm.state.detail?.summary.title, 'Video mẫu');
    expect(vm.state.unavailable, isFalse);
    expect(vm.state.message, contains('Không thể kết nối'));

    // Reload returns 410 -> marks unavailable and clears stale detail
    await vm.load(id: loadedDetail.summary.id, type: ContentType.video);
    expect(vm.state.detail, isNull);
    expect(vm.state.unavailable, isTrue);
  });
}
