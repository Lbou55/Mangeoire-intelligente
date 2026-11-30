// ignore: constant_identifier_names
String API_BASE_URL = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://mangeoire-server.onrender.com',
);

Uri get wsBaseUri {
  final apiUri = Uri.parse(API_BASE_URL);
  return apiUri.replace(
    scheme: apiUri.scheme == 'https' ? 'wss' : 'ws',
  );
}
