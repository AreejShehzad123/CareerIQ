import '../../shared/models/match_reason.dart';

class Event {
  Event({
    required this.slug,
    required this.title,
    required this.type,
    required this.organizer,
    required this.city,
    required this.venue,
    required this.startDate,
    required this.endDate,
    required this.dateConfirmed,
    required this.isOngoing,
    required this.cost,
    required this.description,
    required this.registrationUrl,
    required this.mode,
    required this.tags,
    this.liveSource = '',
  });

  final String slug;
  final String title;
  final String type;
  final String organizer;
  final String city;
  final String venue;
  final String startDate;
  final String endDate;
  final bool dateConfirmed; // false = estimated from an earlier year
  final bool isOngoing; // no fixed date
  final String cost; // Free / Paid / See website
  final String description;
  final String registrationUrl;
  final String mode;
  final List<String> tags;
  final String liveSource; // website a live event was read from, else empty

  bool get isFree => cost == 'Free';
  bool get isOnline => mode == 'online';

  String get place => [
        if (venue.isNotEmpty) venue,
        if (city.isNotEmpty) city,
      ].join(', ');

  /// Opens Google Calendar with the event filled in; nothing is saved until
  /// the student confirms there.
  Uri get calendarUrl {
    // All-day events end on the day after the last one.
    final end = DateTime.parse('${endDate}T00:00:00Z').add(const Duration(days: 1));
    return Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': dateConfirmed ? title : '$title (date to be confirmed)',
      'dates': '${startDate.replaceAll('-', '')}/'
          '${end.toIso8601String().substring(0, 10).replaceAll('-', '')}',
      'location': isOnline ? 'Online' : place,
      'details': '$description\n\n$registrationUrl',
    });
  }

  factory Event.fromJson(Map<String, dynamic> j) => Event(
        slug: j['slug'] as String,
        title: j['title'] as String? ?? '',
        type: j['type'] as String? ?? '',
        organizer: j['organizer'] as String? ?? '',
        city: j['city'] as String? ?? '',
        venue: j['venue'] as String? ?? '',
        startDate: j['start_date'] as String? ?? '',
        endDate: j['end_date'] as String? ?? '',
        dateConfirmed: (j['date_confirmed'] as bool?) ?? false,
        isOngoing: j['recurs'] == 'ongoing',
        cost: j['cost'] as String? ?? 'See website',
        description: j['description'] as String? ?? '',
        registrationUrl: j['registration_url'] as String? ?? '',
        mode: j['mode'] as String? ?? 'onsite',
        tags: (j['tags'] as List?)?.cast<String>() ?? const [],
        liveSource: j['is_live'] == true ? j['source'] as String? ?? '' : '',
      );
}

class EventStats {
  EventStats({
    required this.total,
    required this.online,
    required this.free,
    required this.confirmed,
  });
  final int total;
  final int online;
  final int free;
  final int confirmed;

  factory EventStats.fromJson(Map<String, dynamic> j) => EventStats(
        total: (j['total'] as num?)?.toInt() ?? 0,
        online: (j['online'] as num?)?.toInt() ?? 0,
        free: (j['free'] as num?)?.toInt() ?? 0,
        confirmed: (j['confirmed'] as num?)?.toInt() ?? 0,
      );
}

class EventMatch {
  EventMatch({required this.event, required this.percent, required this.reasons});
  final Event event;
  final int percent;
  final List<MatchReason> reasons;

  factory EventMatch.fromJson(Map<String, dynamic> j) => EventMatch(
        event: Event.fromJson(j),
        percent: (j['match_percentage'] as num?)?.round() ?? 0,
        reasons: (j['match_reasons'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(MatchReason.fromJson)
            .toList(),
      );
}

class RecommendedEvents {
  RecommendedEvents({required this.items, required this.basedOn, required this.city});
  final List<EventMatch> items;
  final List<String> basedOn;
  final String city; // from the profile, '' if not set

  factory RecommendedEvents.fromJson(Map<String, dynamic> j) => RecommendedEvents(
        items: (j['items'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(EventMatch.fromJson)
            .toList(),
        basedOn: (j['based_on'] as List? ?? []).cast<String>(),
        city: j['city'] as String? ?? '',
      );
}

class EventFilter {
  const EventFilter({
    this.type = '',
    this.location = '',
    this.cost = '',
    this.range = '',
  });
  final String type;
  final String location; // '', 'online' or a city
  final String cost;
  final String range;

  EventFilter copyWith({String? type, String? location, String? cost, String? range}) =>
      EventFilter(
        type: type ?? this.type,
        location: location ?? this.location,
        cost: cost ?? this.cost,
        range: range ?? this.range,
      );

  Map<String, dynamic> toQueryParams() => {
        if (type.isNotEmpty) 'type': type,
        if (location == 'online')
          'mode': 'online'
        else if (location.isNotEmpty)
          'city': location,
        if (cost.isNotEmpty) 'cost': cost,
        if (range.isNotEmpty) 'range': range,
      };
}
