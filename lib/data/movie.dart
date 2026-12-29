import 'package:flutter/material.dart';

enum MediaType { movie, series, documentary }

enum Scene { planet, mountains, city, waves, portal, dunes }

class Movie {
  const Movie({
    required this.id,
    required this.title,
    required this.tagline,
    required this.synopsis,
    required this.genres,
    required this.type,
    required this.scene,
    required this.colors,
    required this.rating,
    required this.year,
    required this.age,
    required this.duration,
    required this.cast,
    this.premium = false,
  });

  final String id, title, tagline, synopsis, duration;
  final List<String> genres, cast;
  final MediaType type;
  final Scene scene;
  final List<Color> colors;
  final double rating;
  final int year, age;
  final bool premium;

  Color get accent => colors[1];

  /// Real photograph from Unsplash, loaded over the network.
  String get photoUrl =>
      'https://images.unsplash.com/photo-${_photos[id]}?auto=format&fit=crop&w=800&q=75';

  bool get _family => age <= 7;

  /// Stand-in clip: an open Blender Foundation trailer (CC BY).
  String get clipName => _family ? 'Big Buck Bunny' : 'Sintel';

  /// The clip by picture height. The family clip has no 480p version: that
  /// file is 853 pixels wide, and Android decoders reject odd sizes.
  Map<int, String> get streams {
    const host = 'https://download.blender.org';
    return _family
        ? {for (final h in [720, 1080]) h: '$host/peach/trailer/trailer_${h}p.mov'}
        : {
            for (final h in [480, 720, 1080])
              h: '$host/durian/trailer/sintel_trailer-${h}p.mp4',
          };
  }
}

const _photos = {
  'orbit': '1451187580459-43490279c0fa', // Earth at night from space
  'ember': '1464822759023-fed622ff2c3b', // mountain range
  'neon': '1519501025264-65ba15a82390', // city street at dusk
  'tide': '1505118380757-91f5f5632de0', // ocean from above
  'gate': '1448375240586-882707db888b', // misty forest
  'dune': '1509316785289-025f5b846b35', // desert
  'paper': '1419242902214-272b3f66ee7a', // starry sky
  'static': '1478737270239-2f02b77fc618', // studio microphone
};

/// Original, fictional titles used as demo content.
const catalog = <Movie>[
  Movie(
    id: 'orbit',
    title: 'Last Orbit',
    tagline: 'One signal. No way home.',
    synopsis:
        'A lone engineer on a dying station picks up a transmission sent from Earth forty years in the future.',
    genres: ['Sci-Fi', 'Thriller'],
    type: MediaType.movie,
    scene: Scene.planet,
    colors: [Color(0xFF0B1035), Color(0xFF5B6CFF), Color(0xFFFF8AD1)],
    rating: 8.9,
    year: 2026,
    age: 13,
    duration: '2h 14m',
    cast: ['Ira Vale', 'Noah Kade', 'Mira Sen'],
    premium: true,
  ),
  Movie(
    id: 'ember',
    title: 'Ember Peaks',
    tagline: 'The mountain remembers.',
    synopsis:
        'Two estranged siblings climb a volcanic range to find the village their mother swore never existed.',
    genres: ['Adventure', 'Drama'],
    type: MediaType.movie,
    scene: Scene.mountains,
    colors: [Color(0xFF2A0A12), Color(0xFFFF5A3C), Color(0xFFFFC857)],
    rating: 8.4,
    year: 2025,
    age: 13,
    duration: '1h 58m',
    cast: ['Tara Quinn', 'Eli Moran', 'Sana Rook'],
  ),
  Movie(
    id: 'neon',
    title: 'Neon District',
    tagline: 'Every light hides a debt.',
    synopsis:
        'A courier with a photographic memory becomes the most wanted witness in a city that never switches off.',
    genres: ['Action', 'Crime'],
    type: MediaType.series,
    scene: Scene.city,
    colors: [Color(0xFF12032B), Color(0xFFB03BFF), Color(0xFF35E0D8)],
    rating: 8.7,
    year: 2026,
    age: 16,
    duration: '2 Seasons',
    cast: ['Kai Ren', 'Lena Frost', 'Dev Arlo'],
    premium: true,
  ),
  Movie(
    id: 'tide',
    title: 'Blue Silence',
    tagline: 'Listen to the deep.',
    synopsis:
        'Marine researchers follow a whale song that no species on record should be able to sing.',
    genres: ['Nature', 'Science'],
    type: MediaType.documentary,
    scene: Scene.waves,
    colors: [Color(0xFF021B2B), Color(0xFF0FA3B1), Color(0xFFB5FFE9)],
    rating: 9.1,
    year: 2024,
    age: 0,
    duration: '1h 32m',
    cast: ['Dr. Anu Pell', 'Marco Iyer'],
  ),
  Movie(
    id: 'gate',
    title: 'The Ninth Gate Key',
    tagline: 'Open it once.',
    synopsis: 'A young locksmith inherits a key that opens a different world every midnight.',
    genres: ['Fantasy', 'Family'],
    type: MediaType.series,
    scene: Scene.portal,
    colors: [Color(0xFF06231C), Color(0xFF19C37D), Color(0xFFF7FF9B)],
    rating: 8.1,
    year: 2026,
    age: 7,
    duration: '1 Season',
    cast: ['Pia Noor', 'Sam Vik', 'Ola Grant'],
  ),
  Movie(
    id: 'dune',
    title: 'Glass Desert',
    tagline: 'Water is a rumour.',
    synopsis:
        'A cartographer and a thief cross a crystallised wasteland chasing the last river on the map.',
    genres: ['Adventure', 'Sci-Fi'],
    type: MediaType.movie,
    scene: Scene.dunes,
    colors: [Color(0xFF2B1400), Color(0xFFE08A1E), Color(0xFFFFE2A8)],
    rating: 7.9,
    year: 2025,
    age: 13,
    duration: '2h 03m',
    cast: ['Rey Castell', 'Ami Dor'],
  ),
  Movie(
    id: 'paper',
    title: 'Paper Comets',
    tagline: 'Small wishes, big skies.',
    synopsis: 'A girl and her grandfather build kites that can carry messages to the stars.',
    genres: ['Family', 'Animation'],
    type: MediaType.movie,
    scene: Scene.planet,
    colors: [Color(0xFF23104A), Color(0xFFFF7AA8), Color(0xFFFFE27A)],
    rating: 8.3,
    year: 2024,
    age: 0,
    duration: '1h 36m',
    cast: ['Lulu Hart', 'Ben Oss'],
  ),
  Movie(
    id: 'static',
    title: 'Static Hour',
    tagline: 'Do not answer after 3 AM.',
    synopsis:
        'A night radio host realises that one caller is describing events before they happen.',
    genres: ['Horror', 'Thriller'],
    type: MediaType.series,
    scene: Scene.portal,
    colors: [Color(0xFF120303), Color(0xFFC1121F), Color(0xFFFF9B85)],
    rating: 7.8,
    year: 2026,
    age: 18,
    duration: '1 Season',
    cast: ['Jon Mercer', 'Ivy Lock'],
    premium: true,
  ),
];
