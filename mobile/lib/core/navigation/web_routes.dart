/// Maps a web path (as the backend writes it into chat replies, insight actions
/// and notifications) to the matching mobile route. Stale `/dashboard/...` links
/// from the old web IA are supported. Returns null for unknown paths.
String? mobileRouteFor(String href) {
  final trimmed = href.trim();
  if (trimmed.isEmpty || !trimmed.startsWith('/')) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  final query = uri.hasQuery ? '?${uri.query}' : '';

  switch (uri.path) {
    case '/':
    case '/dashboard':
      return '/dashboard';
    case '/transactions':
    case '/receipts':
    case '/dashboard/transactions':
    case '/dashboard/recurring':
      return '/transactions';
    case '/income-expense':
    case '/dashboard/income-expense':
      return '/income-expense';
    case '/goals':
    case '/dashboard/goals':
      return '/goals$query';
    case '/dashboard/envelopes':
      return '/goals?sekme=zarflar';
    case '/learn':
      return '/learn';
    case '/chat':
      return '/chat';
    case '/chat/history':
      return '/chat/history';
    case '/family':
      return '/family';
    case '/account':
      return '/account';
    case '/account/memory':
      return '/account/memory';
  }
  return null;
}
