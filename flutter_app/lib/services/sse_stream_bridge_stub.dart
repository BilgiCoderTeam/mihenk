bool get supportsFetchSseStream => false;

Stream<String> postFetchSseLines({
  required String url,
  required Map<String, String> headers,
  required String body,
}) async* {
  throw UnsupportedError('Fetch SSE stream is only available on web.');
}
