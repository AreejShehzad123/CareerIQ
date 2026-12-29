import 'package:careeriq/features/careers/career_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Career.fromJson parses the API payload', () {
    final career = Career.fromJson({
      'slug': 'software-engineer',
      'title': 'Software Engineer',
      'field': 'Information Technology',
      'description': 'Builds software.',
      'sectors': ['Software houses'],
      'growth_outlook': 'High',
      'riasec': 'IRC',
      'mbti_fit': ['INTJ'],
      'required_skills': {'python': 4, 'databases': 3},
    });
    expect(career.requiredSkills['python'], 4);
    expect(career.mbtiFit, ['INTJ']);
  });

  test('CareerPage computes total pages', () {
    final page = CareerPage(items: const [], total: 25, page: 1, perPage: 12);
    expect(page.totalPages, 3);
  });

  test('CareersQuery equality works for provider caching', () {
    expect(const CareersQuery(q: 'a', page: 2), const CareersQuery(q: 'a', page: 2));
    expect(const CareersQuery(q: 'a') == const CareersQuery(q: 'b'), isFalse);
  });
}
