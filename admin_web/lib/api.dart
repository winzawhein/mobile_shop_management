import 'dart:convert';
import 'package:http/http.dart' as http;

typedef Data = Map<String, dynamic>;

class AdminApi {
  static const url = 'https://tzmmqezyghnigtvvyykw.supabase.co';
  static const key = 'sb_publishable_OjoCH4Yt6-vxrefhWt0Dog_T1PuKcE_';
  String token = '', refreshToken = '';
  int expiry = 0;
  Future<Data> post(String path, Data body) async {
    final r = await http
        .post(
          Uri.parse(url + path),
          headers: {
            'apikey': key,
            'Content-Type': 'application/json',
            if (token.isNotEmpty) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 35));
    final Data data = r.body.isEmpty
        ? {}
        : jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode >= 400) {
      throw path.startsWith('/auth/') ? 'login' : data['error'] ?? 'operation';
    }
    return data;
  }

  Future<void> auth(String type, Data input) async {
    final r = await post('/auth/v1/token?grant_type=$type', input);
    token = r['access_token'];
    refreshToken = r['refresh_token'];
    expiry = r['expires_at'];
  }

  Future<Data> send(Data input) async {
    if (DateTime.now().millisecondsSinceEpoch ~/ 1000 + 60 >= expiry) {
      await auth('refresh_token', {'refresh_token': refreshToken});
    }
    return post(
      input.remove('_original') == true
          ? '/functions/v1/original-shop/api/admin'
          : '/functions/v1/shop-admin',
      input,
    );
  }

  Future<void> logout() async {
    try {
      if (token.isNotEmpty) await post('/auth/v1/logout?scope=local', {});
    } finally {
      clear();
    }
  }

  void clear() {
    token = '';
    refreshToken = '';
    expiry = 0;
  }
}
