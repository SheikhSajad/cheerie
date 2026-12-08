import 'package:supabase_flutter/supabase_flutter.dart';

import 'errors.dart';

/// Thin wrapper over the Cheerie server API: Postgres RPC functions
/// (public.chit_*) and the `chit` edge function.
class Api {
  SupabaseClient get _c => Supabase.instance.client;

  static final _code = RegExp(r'^[A-Z_]{3,40}$');

  Future<dynamic> rpc(String fn, Map<String, dynamic> params) async {
    try {
      return await _c.rpc(fn, params: params);
    } on PostgrestException catch (e) {
      final m = e.message.trim();
      throw ApiException(_code.hasMatch(m) ? m : 'SERVER_ERROR');
    } catch (e) {
      throw ApiException('OFFLINE');
    }
  }

  Future<Map<String, dynamic>> fn(String action, Map<String, dynamic> body) async {
    try {
      final r = await _c.functions.invoke('chit', body: {'action': action, ...body});
      final d = r.data;
      return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    } on FunctionException catch (e) {
      final d = e.details;
      final code = (d is Map && d['error'] is String) ? d['error'] as String : 'SERVER_ERROR';
      throw ApiException(code);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('OFFLINE');
    }
  }
}

final api = Api();
