import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:terralogic/core/cloudinary_service.dart';

void main() {
  test('uploads a multipart image and returns the secure URL', () async {
    final client = MockClient((request) async {
      expect(
        request.url.toString(),
        'https://api.cloudinary.com/v1_1/pmctflim/image/upload',
      );
      expect(request.method, 'POST');
      expect(
        request.headers['content-type'],
        startsWith('multipart/form-data;'),
      );
      expect(request, isA<http.Request>());
      final body = (request as http.Request).body;
      expect(body, contains('name="upload_preset"'));
      expect(body, contains('terralogic_preset'));
      expect(body, contains('name="file"; filename="photo.jpg"'));
      return http.Response(
        jsonEncode({
          'secure_url':
              'https://res.cloudinary.com/example/image/upload/photo.jpg',
        }),
        200,
      );
    });
    addTearDown(client.close);

    final directory = await Directory.systemTemp.createTemp('cloudinary-test-');
    addTearDown(() => directory.delete(recursive: true));
    final imageFile = File(
      '${directory.path}${Platform.pathSeparator}photo.jpg',
    );
    await imageFile.writeAsBytes([1, 2, 3]);

    final url = await CloudinaryService(client: client).uploadImage(imageFile);

    expect(url, 'https://res.cloudinary.com/example/image/upload/photo.jpg');
  });

  test('returns null when the response has no secure URL', () async {
    final client = MockClient(
      (_) async => http.Response(jsonEncode({'public_id': 'photo'}), 200),
    );
    addTearDown(client.close);

    final directory = await Directory.systemTemp.createTemp('cloudinary-test-');
    addTearDown(() => directory.delete(recursive: true));
    final imageFile = File(
      '${directory.path}${Platform.pathSeparator}photo.jpg',
    );
    await imageFile.writeAsBytes([1, 2, 3]);

    expect(
      await CloudinaryService(client: client).uploadImage(imageFile),
      isNull,
    );
  });
}
