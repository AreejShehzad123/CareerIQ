import 'support/app_harness.dart';
import 'support/layout_suite.dart';

void main() {
  final career = apiFixtures['career'];
  layoutSuite('empty', [
    '/', '/profile', '/personality', '/skills', '/interests',
    '/careers', '/careers/$career', '/gaps', '/gaps/$career', '/roadmap', '/roadmap/$career',
    '/interview', '/reports', '/analytics', '/numerology', '/numerology/edit',
    '/numerology/career-insights', '/achievements', '/study', '/digest', '/certifications',
  ]);
}
