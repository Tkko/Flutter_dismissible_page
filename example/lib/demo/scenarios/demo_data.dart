import 'package:material_ui/material_ui.dart';

class DemoPhoto {
  const DemoPhoto(this.name, this.title, this.place);

  /// Its file in `assets/photos`.
  final String name;
  final String title;
  final String place;

  String get asset => 'assets/photos/$name.webp';
}

final demoPhotos = <DemoPhoto>[
  const DemoPhoto('alpine_lake', 'Alpine lake', 'Dolomites'),
  const DemoPhoto('steak', 'Charcoal steak', 'Lisbon'),
  const DemoPhoto('golden_valley', 'Golden valley', 'Yosemite'),
  const DemoPhoto('salad', 'Fresh salad', 'Tbilisi'),
  const DemoPhoto(
    'forest_path',
    'Forest path',
    'Black Forest',
  ),
  const DemoPhoto('pizza_board', 'Pizza board', 'Marrakesh'),
  const DemoPhoto('misty_ridge', 'Misty ridge', 'Lofoten'),
  const DemoPhoto('pancakes', 'Pancake stack', 'Osaka'),
];

const _boats = DemoPhoto('boats', 'Rowing out', 'Braies');
const _beach = DemoPhoto('beach', 'First light', 'Tulum');
const _stars = DemoPhoto('milky_way', 'Milky Way', 'Alps');
const _falls = DemoPhoto('waterfall', 'The falls', 'Oregon');
const _road = DemoPhoto('red_road', 'Red road', 'Nevada');
const _woods = DemoPhoto('tall_trees', 'Tall trees', 'Sintra');
const _city = DemoPhoto('chicago', 'Lake Michigan', 'Chicago');
const _avenue = DemoPhoto('avenue', 'Avenue', 'New York');
const _sunrise = DemoPhoto('sunrise', 'Sunrise', 'New York');
const _coffee = DemoPhoto('flat_white', 'Flat white', 'Porto');
const _pizza = DemoPhoto('pizza', 'Friday pizza', 'Naples');
const _pug = DemoPhoto('pug', 'Biscuit', 'Home');
const _cat = DemoPhoto('cat', 'Miso', 'Home');
const _dusk = DemoPhoto('dusk', 'Violet hour', 'Izu');
const _meadow = DemoPhoto('meadow', 'Fairy Glen', 'Isle of Skye');
const _granite = DemoPhoto('granite', 'El Capitan', 'Yosemite');
const _cafe = DemoPhoto('cafe', 'Corner cafe', 'Berlin');

/// The camera roll of the photo viewer.
final galleryPhotos = <DemoPhoto>[
  _boats, _pug, _stars, _coffee, _falls, _city, _beach, _pizza, _road, //
  _cat, _woods, _sunrise, _meadow, _cafe, _dusk, _avenue, _granite,
];

/// Somebody who posted a few pictures today.
class DemoAuthor {
  const DemoAuthor(this.name, this.photos);

  final String name;
  final List<DemoPhoto> photos;

  String get tag => 'author-$name';
}

final demoAuthors = <DemoAuthor>[
  const DemoAuthor('Nina', [_beach, _dusk, _boats]),
  const DemoAuthor('Luka', [_stars, _road]),
  const DemoAuthor('Sophie', [_coffee, _pizza, _cafe]),
  const DemoAuthor('Marco', [_pug, _cat]),
  const DemoAuthor('Aiko', [_falls, _woods, _meadow]),
  const DemoAuthor('Omar', [_city, _sunrise, _avenue]),
];

/// A vertical video. The demo has no video player, so a slow camera move over a
/// picture stands in for one.
class DemoClip {
  const DemoClip(
    this.photo,
    this.author,
    this.caption,
    this.sound, {
    required this.likes,
  });

  final DemoPhoto photo;
  final String author;
  final String caption;
  final String sound;
  final String likes;
}

final demoClips = <DemoClip>[
  const DemoClip(
    _falls,
    'aiko.outside',
    'Woke up at 5 for this and it was worth it',
    'Low Tide · Paper Planes',
    likes: '48.2K',
  ),
  const DemoClip(
    _boats,
    'nina.travels',
    'Rent the boat. Always rent the boat.',
    'Sunday Atlas · Golden Hour',
    likes: '12.9K',
  ),
  const DemoClip(
    _city,
    'omar.fromabove',
    'Chicago, two minutes before the lights came on',
    'Neon Harbor · Midnight Drive',
    likes: '31.4K',
  ),
];

const demoComments = <(String, String, String)>[
  ('luka.b', 'The way the light hits the bridge', '2h'),
  ('sophie.m', 'Adding this to the list right now', '2h'),
  ('marco', 'Is it always this empty in the morning?', '3h'),
  ('mira.k', 'I was there last week and saw only fog', '4h'),
  ('jonas_w', 'What lens is this?', '5h'),
  ('dario', 'My knees hurt just looking at that trail', '5h'),
  ('lena', 'The sound choice is perfect', '6h'),
  ('omar.fromabove', 'Now do it with a drone', '7h'),
  ('tornike', 'Smooth from the first frame to the last', '8h'),
  ('priya', 'Sending this to everyone I know', '9h'),
];

class DemoProduct {
  const DemoProduct(this.photo, this.name, this.price, this.blurb);

  final DemoPhoto photo;
  final String name;
  final int price;
  final String blurb;

  String get tag => 'product-${photo.name}';
}

final demoProducts = <DemoProduct>[
  DemoProduct(
    demoPhotos[0],
    'Alpine Lake',
    48,
    'Giclée print on 310 gsm cotton paper, signed and numbered.',
  ),
  DemoProduct(
    demoPhotos[2],
    'Golden Valley',
    56,
    'Warm morning light over the valley floor, shot on 35 mm film.',
  ),
  DemoProduct(
    demoPhotos[4],
    'Forest Path',
    42,
    'A quiet path through old spruce, printed with pigment inks.',
  ),
  DemoProduct(
    demoPhotos[6],
    'Misty Ridge',
    64,
    'Low cloud rolling over the ridge at first light.',
  ),
];

class DemoTrack {
  const DemoTrack(this.title, this.artist, this.top, this.bottom, this.icon);

  final String title;
  final String artist;
  final Color top;
  final Color bottom;
  final IconData icon;
}

const demoTracks = <DemoTrack>[
  DemoTrack(
    'Midnight Drive',
    'Neon Harbor',
    Color(0xff7b5cff),
    Color(0xff1b1245),
    Icons.nightlight_round,
  ),
  DemoTrack(
    'Golden Hour',
    'Sunday Atlas',
    Color(0xffff9a5c),
    Color(0xff5c1f2e),
    Icons.wb_twilight,
  ),
  DemoTrack(
    'Glass Rooms',
    'Violet Static',
    Color(0xff2ec4b6),
    Color(0xff0b2a35),
    Icons.blur_on,
  ),
  DemoTrack(
    'Paper Planes',
    'Low Tide',
    Color(0xffff5c8a),
    Color(0xff3a1030),
    Icons.flight,
  ),
  DemoTrack(
    'Slow Burn',
    'Ember & Oak',
    Color(0xffffc857),
    Color(0xff3d2108),
    Icons.local_fire_department,
  ),
];

class DemoMessage {
  const DemoMessage(this.text, {required this.mine});

  final String text;
  final bool mine;
}

class DemoContact {
  const DemoContact(
    this.name,
    this.color,
    this.preview,
    this.time,
    this.messages, {
    this.unread = 0,
  });

  final String name;
  final Color color;
  final String preview;
  final String time;
  final int unread;
  final List<DemoMessage> messages;

  String get initials => name.split(' ').map((part) => part[0]).take(2).join();
}

const demoContacts = <DemoContact>[
  DemoContact(
    'Nina Okafor',
    Color(0xff7b5cff),
    'Sent you the final mockups',
    '9:41',
    [
      DemoMessage('Hey! Are the new screens ready?', mine: false),
      DemoMessage('Almost. Polishing the dismiss animation.', mine: true),
      DemoMessage('The spring on release feels so good', mine: false),
      DemoMessage('Right? It follows your finger now.', mine: true),
      DemoMessage('Sent you the final mockups', mine: false),
    ],
    unread: 2,
  ),
  DemoContact(
    'Luka Beridze',
    Color(0xff2ec4b6),
    'Lunch at 1?',
    '9:12',
    [
      DemoMessage('Lunch at 1?', mine: false),
      DemoMessage('Perfect, same place as last time', mine: true),
    ],
  ),
  DemoContact(
    'Design Crit',
    Color(0xffff7a59),
    'Maya: pushing the review to Friday',
    'Mon',
    [
      DemoMessage('Pushing the review to Friday', mine: false),
      DemoMessage('Works for me', mine: true),
      DemoMessage('Bring the motion specs', mine: false),
    ],
    unread: 1,
  ),
  DemoContact(
    'Sophie Martin',
    Color(0xffff5c8a),
    'Thanks again for the help!',
    'Sun',
    [
      DemoMessage('Thanks again for the help!', mine: false),
      DemoMessage('Anytime', mine: true),
    ],
  ),
  DemoContact(
    'Tornike',
    Color(0xff00d573),
    'Swipe right to go back',
    'Sat',
    [
      DemoMessage('Swipe right anywhere to go back', mine: false),
      DemoMessage('Like a native iOS screen?', mine: true),
      DemoMessage('Exactly, and it works on Android too', mine: false),
    ],
  ),
];

class DemoStory {
  const DemoStory({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.photo,
    required this.paragraphs,
  });

  final String category;
  final String title;
  final String subtitle;
  final DemoPhoto photo;
  final List<String> paragraphs;

  String get tag => 'story-${photo.name}';
}

final demoStories = <DemoStory>[
  DemoStory(
    category: 'TRAVEL',
    title: 'Valleys that never sleep',
    subtitle: 'Three days chasing golden hour',
    photo: demoPhotos[2],
    paragraphs: const [
      'Long before sunrise the valley floor is already awake. Photographers '
          'line the meadow, thermoses in hand, waiting for the first light to '
          'catch the granite.',
      'We spent three days moving with the sun: up before dawn, a long lunch '
          'while the light turned harsh, and back out for the hour when '
          'everything glows.',
      'The best frame of the trip was an accident, taken while packing up '
          'after the light had supposedly gone.',
    ],
  ),
  DemoStory(
    category: 'FOOD',
    title: 'Slow mornings, tall stacks',
    subtitle: 'Where Osaka goes for pancakes',
    photo: demoPhotos[7],
    paragraphs: const [
      'The best pancakes in the city are served at 8 a.m. from a counter with '
          'six stools and a line that never gets shorter.',
      'Nobody rushes you. The batter has rested since the night before, and '
          'the cook knows exactly how long each side needs.',
      'Order the house stack, pour the syrup slowly, and walk home through '
          'the quiet streets.',
    ],
  ),
  DemoStory(
    category: 'WILD',
    title: 'Above the cloud line',
    subtitle: 'A winter ridge walk in Lofoten',
    photo: demoPhotos[6],
    paragraphs: const [
      'The trail starts in fog and ends in sunshine. Somewhere around the '
          'second ridge you climb out of the cloud and the whole sea of white '
          'spreads out below you.',
      'It is cold, quiet and completely worth the early alarm.',
      'Pack layers, bring more water than you think you need, and start '
          'before the wind picks up.',
    ],
  ),
];
