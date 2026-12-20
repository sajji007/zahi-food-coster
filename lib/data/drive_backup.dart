import 'dart:async';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

class DriveFileInfo {
  final String id;
  final String name;
  final DateTime? modified;
  final int? size;
  DriveFileInfo(this.id, this.name, this.modified, this.size);
}

/// Google Drive backup. Uses the "drive.file" permission, so the app only
/// sees files it created itself (in the folder "Zahi Food Coster Backups").
///
/// Needs a one-time Google Cloud setup (see docs/GOOGLE_DRIVE_SETUP.md).
class DriveBackup {
  static const folderName = 'Zahi Food Coster Backups';
  static const scopes = [drive.DriveApi.driveFileScope];

  /// Optional web client id, passed at build time with
  /// --dart-define=GOOGLE_SERVER_CLIENT_ID=xxxx.apps.googleusercontent.com
  static const serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  static bool _init = false;
  drive.DriveApi? _api;

  Future<drive.DriveApi> _connect({bool interactive = true}) async {
    if (_api != null) return _api!;
    if (!_init) {
      await GoogleSignIn.instance.initialize(serverClientId: serverClientId.isEmpty ? null : serverClientId);
      _init = true;
    }
    final client = GoogleSignIn.instance.authorizationClient;
    var auth = await client.authorizationForScopes(scopes);
    if (auth == null) {
      if (!interactive) throw StateError('Not connected to Google Drive');
      auth = await client.authorizeScopes(scopes);
    }
    final http.Client c = auth.authClient(scopes: scopes);
    _api = drive.DriveApi(c);
    return _api!;
  }

  Future<String> _folder(drive.DriveApi api) async {
    final q = "mimeType='application/vnd.google-apps.folder' and name='$folderName' and trashed=false";
    final r = await api.files.list(q: q, spaces: 'drive', $fields: 'files(id,name)');
    if (r.files != null && r.files!.isNotEmpty) return r.files!.first.id!;
    final f = await api.files.create(
      drive.File()
        ..name = folderName
        ..mimeType = 'application/vnd.google-apps.folder',
    );
    return f.id!;
  }

  Future<DriveFileInfo> upload(List<int> bytes, String name) async {
    final api = await _connect();
    final folder = await _folder(api);
    final media = drive.Media(Stream.value(bytes), bytes.length, contentType: 'application/json');
    final f = await api.files.create(
      drive.File()
        ..name = name
        ..parents = [folder],
      uploadMedia: media,
      $fields: 'id,name,modifiedTime,size',
    );
    return DriveFileInfo(f.id!, f.name ?? name, f.modifiedTime, int.tryParse(f.size ?? ''));
  }

  Future<List<DriveFileInfo>> list() async {
    final api = await _connect();
    final folder = await _folder(api);
    final r = await api.files.list(
      q: "'$folder' in parents and trashed=false",
      orderBy: 'modifiedTime desc',
      $fields: 'files(id,name,modifiedTime,size)',
      pageSize: 50,
    );
    return [for (final f in r.files ?? <drive.File>[]) DriveFileInfo(f.id!, f.name ?? '', f.modifiedTime, int.tryParse(f.size ?? ''))];
  }

  Future<List<int>> download(String id) async {
    final api = await _connect();
    final media = await api.files.get(id, downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
    final out = <int>[];
    await for (final chunk in media.stream) {
      out.addAll(chunk);
    }
    return out;
  }

  Future<void> disconnect() async {
    _api = null;
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
  }
}
