import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class CloudinaryService {
  const CloudinaryService({http.Client? client}) : _client = client;

  static const _uploadEndpoint =
      'https://api.cloudinary.com/v1_1/pmctflim/image/upload';
  static const _uploadPreset = 'terralogic_preset';

  final http.Client? _client;

  Future<String?> uploadImage(File imageFile) async {
    final request = http.MultipartRequest('POST', Uri.parse(_uploadEndpoint))
      ..fields['upload_preset'] = _uploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', imageFile.path));

    final streamedResponse = await (_client?.send(request) ?? request.send())
        .timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamedResponse);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Cloudinary image upload failed with status ${response.statusCode}.',
      );
    }

    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('Invalid Cloudinary upload response.');
    }

    final secureUrl = payload['secure_url'];
    if (secureUrl == null) return null;
    if (secureUrl is! String || secureUrl.trim().isEmpty) {
      throw const FormatException('Cloudinary returned an invalid secure_url.');
    }

    final uri = Uri.tryParse(secureUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('Cloudinary did not return an HTTPS URL.');
    }
    return secureUrl;
  }
}
