import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../theme/app_colors.dart';

class _DealDostiImageCacheManager extends CacheManager with ImageCacheManager {
  static const key = 'dd_img_cache_v2';
  static final _DealDostiImageCacheManager _instance =
      _DealDostiImageCacheManager._();

  factory _DealDostiImageCacheManager() => _instance;

  _DealDostiImageCacheManager._()
      : super(
          Config(
            key,
            stalePeriod: const Duration(days: 14),
            maxNrOfCacheObjects: 1500,
            fileService: _DioImageFileService(),
          ),
        );
}

class _DioImageFileService extends FileService {
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 25),
      responseType: ResponseType.stream,
      followRedirects: true,
      validateStatus: (status) => status != null && status < 500,
    ),
  );

  @override
  int get concurrentFetches => 6;

  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    final res = await _dio.get<ResponseBody>(
      url,
      options: Options(
        headers: headers,
        responseType: ResponseType.stream,
      ),
    );
    return _DioFileServiceResponse(res);
  }
}

class _DioFileServiceResponse implements FileServiceResponse {
  final DateTime _receivedTime = DateTime.now();
  final Response<ResponseBody> _response;

  _DioFileServiceResponse(this._response);

  @override
  Stream<List<int>> get content =>
      _response.data?.stream.cast<List<int>>() ?? const Stream.empty();

  @override
  int? get contentLength {
    final cl = _response.headers.value(HttpHeaders.contentLengthHeader);
    return cl == null ? null : int.tryParse(cl);
  }

  @override
  int get statusCode => _response.statusCode ?? 200;

  @override
  DateTime get validTill => _receivedTime.add(const Duration(days: 14));

  @override
  String? get eTag => _response.headers.value(HttpHeaders.etagHeader);

  @override
  String get fileExtension {
    final ct = _response.headers.value(HttpHeaders.contentTypeHeader);
    if (ct == null) return '';
    final lower = ct.toLowerCase();
    if (lower.contains('jpeg') || lower.contains('jpg')) return '.jpg';
    if (lower.contains('png')) return '.png';
    if (lower.contains('webp')) return '.webp';
    if (lower.contains('gif')) return '.gif';
    return '';
  }
}

class CachedImg extends StatelessWidget {
  static final _DealDostiImageCacheManager _cacheManager =
      _DealDostiImageCacheManager();

  static bool _ramCacheConfigured = false;
  static void _ensureRamCache() {
    if (_ramCacheConfigured) return;
    _ramCacheConfigured = true;
    final cache = PaintingBinding.instance.imageCache;
    if (cache.maximumSize < 2000) cache.maximumSize = 2000;
    if (cache.maximumSizeBytes < (256 << 20)) {
      cache.maximumSizeBytes = 256 << 20;
    }
  }

  final String url;
  final BoxFit fit;
  final int memCacheWidth;
  final Widget? fallback;

  const CachedImg({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.memCacheWidth = 400,
    this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    _ensureRamCache();
    if (url.isEmpty) {
      return fallback ?? Container(color: AppColors.inputFill);
    }
    return CachedNetworkImage(
      imageUrl: url,
      cacheManager: _cacheManager,
      fit: fit,
      memCacheWidth: memCacheWidth,
      maxWidthDiskCache: 600,
      filterQuality: FilterQuality.low,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholderFadeInDuration: Duration.zero,
      placeholder: (_, _) => Container(color: const Color(0xFFF3F4F6)),
      errorWidget: (_, _, _) =>
          fallback ??
          Container(
            color: AppColors.inputFill,
            child: const Icon(
              Icons.image_outlined,
              color: AppColors.textHint,
            ),
          ),
    );
  }

  /// Pre-warms Flutter's ImageCache and disk cache without requiring a BuildContext.
  static void precacheUrls(
    Iterable<String> resolvedUrls, {
    int width = 400,
  }) {
    _ensureRamCache();
    for (final url in resolvedUrls) {
      if (url.isEmpty) continue;
      final stream = ResizeImage(
        CachedNetworkImageProvider(url, cacheManager: _cacheManager),
        width: width,
      ).resolve(ImageConfiguration.empty);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (_, _) => stream.removeListener(listener),
        onError: (_, _) => stream.removeListener(listener),
      );
      stream.addListener(listener);
    }
  }
}
