import 'dart:async';
import 'dart:io';

/// True when a load failed for lack of a usable connection, so a screen
/// can say "you're offline" instead of a generic failure (tasks 5.21).
///
/// The data layer is supabase_flutter: with no route it throws
/// [SocketException], and a request that dies mid-flight comes back as
/// package:http's ClientException. core does not depend on package:http,
/// so that one is matched by type name rather than by import.
bool isOfflineFailure(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error.runtimeType.toString() == 'ClientException';
