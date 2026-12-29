import 'support/app_harness.dart';
import 'support/layout_suite.dart';

void main() {
  final career = apiFixtures['career'];
  final interviews = apiFixtures['interviews'] as List;
  final userId = ((apiFixtures['full'] as Map)['user'] as Map)['id'];

  layoutSuite('full', [
    '/', '/profile', '/settings',
    '/personality', '/skills', '/interests',
    '/careers', '/careers/$career', '/compare',
    '/gaps', '/gaps/$career', '/roadmap', '/roadmap/$career',
    '/interview', for (final id in interviews) '/interview/$id',
    '/reports', '/analytics',
    '/numerology', '/numerology/edit', '/numerology/career-insights', '/numerology/number/11',
    '/admin', '/admin/users', '/admin/users/$userId', '/admin/careers',
    '/admin/careers/new', '/admin/careers/edit/$career',
  ]);
}
