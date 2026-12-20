import 'curriculum_module.dart';
import 'language_track.dart';
import 'module_config.dart';
import 'module_type.dart';

/// The fixed set of playable modules.
///
/// `firestore.rules` and the hint function each hold a copy of parts of this
/// list. After changing it, run `dart run tool/generate_module_catalogs.dart`;
/// `test/module_catalogs_test.dart` fails while the copies are out of date.
class Curriculum {
  static const List<CurriculumModule> modules = [
    CurriculumModule(
      id: 'arduino-wokwi-starter',
      type: ModuleType.arduinoSimulator,
      track: LanguageTrack.arduino,
      trackOrder: 1,
      title: 'ESP32 Lab: HTTP API Request',
      description:
          'Connect to Wokwi-GUEST and fetch live JSON from a public web API.',
      xpReward: 200,
      hint:
          'Press the green play button, then check the serial monitor for the HTTP status and JSON response.',
      config: ArduinoSimulatorConfig(
        projectUrl: 'https://wokwi.com/projects/377140251430773761',
        instruction:
            'Run the simulation, then read the serial monitor under the board. If the first request fails, wait: the sketch tries again every 20 seconds.',
        checkpoints: [
          LabCheckpoint(
            question: 'Which HTTP response code does the serial monitor print?',
            answers: ['200', '200 OK'],
            explanation: '200 means the server understood and answered.',
          ),
          LabCheckpoint(
            question: 'What is the value of "title" in the JSON response?',
            answers: ['delectus aut autem'],
            explanation:
                'You just read a field from a live web API on a microcontroller.',
          ),
        ],
      ),
      initialCode: '',
    ),
    CurriculumModule(
      id: 'arduino-blink-timing',
      type: ModuleType.arduinoSimulator,
      track: LanguageTrack.arduino,
      trackOrder: 2,
      title: 'Uno Lab: Blink Timing',
      description:
          'Control an LED with digitalWrite() and work out its timing from two delays.',
      xpReward: 250,
      hint:
          'One blink is the ON delay plus the OFF delay. Two blinks a second leaves 500 ms for each blink.',
      config: ArduinoSimulatorConfig(
        projectUrl: 'https://wokwi.com/projects/new/arduino-uno',
        instruction:
            'Copy the sketch into Wokwi, run it, and watch the LED marked L.',
        starterSketch: '''
const int ON_MS = 250;
const int OFF_MS = 750;
int blinks = 0;

void setup() {
  Serial.begin(9600);
  pinMode(LED_BUILTIN, OUTPUT);
}

void loop() {
  digitalWrite(LED_BUILTIN, HIGH);
  delay(ON_MS);
  digitalWrite(LED_BUILTIN, LOW);
  delay(OFF_MS);

  blinks++;
  Serial.print(blinks);
  Serial.print(" blinks after ");
  Serial.print(millis() / 1000);
  Serial.println(" s");
}
''',
        checkpoints: [
          LabCheckpoint(
            question:
                'Run the sketch unchanged. How many seconds do 5 blinks take?',
            answers: ['5', '5 s', '5 seconds', 'five'],
            explanation: 'Each blink is 250 ms on plus 750 ms off: 1 second.',
          ),
          LabCheckpoint(
            question:
                'Make the LED blink twice a second, on for half of the time. '
                'Which value do ON_MS and OFF_MS both need?',
            answers: ['250', '250 ms'],
            explanation:
                'Half a second per blink, split evenly: a 50% duty cycle.',
          ),
        ],
      ),
      initialCode: '',
    ),
    CurriculumModule(
      id: 'arduino-integer-overflow',
      type: ModuleType.arduinoSimulator,
      track: LanguageTrack.arduino,
      trackOrder: 3,
      title: 'Uno Lab: The Shrinking Total',
      description:
          'Add up a list of numbers on an Uno and find out why the answer is wrong.',
      xpReward: 350,
      hint:
          'An int on the Uno is 16 bits wide, so it cannot hold more than 32767. Which type is wider?',
      config: ArduinoSimulatorConfig(
        projectUrl: 'https://wokwi.com/projects/new/arduino-uno',
        instruction:
            'Copy the sketch into Wokwi and run it. The code is right, yet the total is too small.',
        starterSketch: '''
// Adds every multiple of 7 below 1000.
void setup() {
  Serial.begin(9600);

  int total = 0;
  for (int n = 7; n < 1000; n += 7) {
    total += n;
  }

  Serial.print("Total: ");
  Serial.println(total);
}

void loop() {}
''',
        checkpoints: [
          LabCheckpoint(
            question: 'Which total does the serial monitor print?',
            answers: ['5535'],
            explanation:
                'The sum passed 32767, the largest 16-bit int, and wrapped around.',
          ),
          LabCheckpoint(
            question:
                'Change the type of total from int to long and run it again. '
                'What is the real total?',
            answers: ['71071'],
            explanation: 'A long is 32 bits wide on the Uno, so the sum fits.',
          ),
        ],
      ),
      initialCode: '',
    ),
    CurriculumModule(
      id: 'cyber-warmup',
      type: ModuleType.cybersecurityRoom,
      track: LanguageTrack.cybersecurity,
      trackOrder: 1,
      title: 'Cyber Lab: Warmup Web Server',
      description:
          'Explore a safe simulated server and capture your first flag.',
      xpReward: 350,
      hint: 'Use the simulated terminal to explore target.thm.',
      config: CyberSecurityConfig(
        roomAsset: 'assets/rooms/warmup_web_server.json',
      ),
      initialCode: '',
    ),
    CurriculumModule(
      id: 'cyber-default-credentials',
      type: ModuleType.cybersecurityRoom,
      track: LanguageTrack.cybersecurity,
      trackOrder: 2,
      title: 'Cyber Lab: Vulnerable Website',
      description:
          'Explore a fake browser login and a safe SQL injection lesson.',
      xpReward: 375,
      hint: 'Use the browser mockup and its simulated Inspect panel.',
      config: CyberSecurityConfig(
        roomAsset: 'assets/rooms/browser_sql_login.json',
      ),
      initialCode: '',
    ),
    CurriculumModule(
      id: 'cyber-spot-the-phish',
      type: ModuleType.cybersecurityRoom,
      track: LanguageTrack.cybersecurity,
      trackOrder: 3,
      title: 'Cyber Lab: Spot the Phish',
      description:
          'Inspect a fictional email and find its hidden warning signs.',
      xpReward: 400,
      hint: 'Pause and inspect the sender, wording, and link destination.',
      config: CyberSecurityConfig(
        roomAsset: 'assets/rooms/spot_the_phish.json',
      ),
      initialCode: '',
    ),
    CurriculumModule(
      id: 'cyber-save-your-laptop',
      type: ModuleType.cybersecurityRoom,
      track: LanguageTrack.cybersecurity,
      trackOrder: 4,
      title: 'Cyber Lab: Save Your Laptop',
      description:
          'Contain a scripted malware incident before it harms the system.',
      xpReward: 500,
      hint:
          'Identify the rogue process, isolate its network path, then restore safely.',
      config: CyberSecurityConfig(
        roomAsset: 'assets/rooms/save_your_laptop.json',
      ),
      initialCode: '',
    ),
    CurriculumModule(
      id: 'cyber-free-wifi-trap',
      type: ModuleType.cybersecurityRoom,
      track: LanguageTrack.cybersecurity,
      trackOrder: 5,
      title: 'Cyber Lab: The Free WiFi Trap',
      description:
          'Inspect a suspicious public-WiFi connection before signing in.',
      xpReward: 550,
      hint: 'Verify the URL and certificate before entering any credentials.',
      config: CyberSecurityConfig(
        roomAsset: 'assets/rooms/free_wifi_trap.json',
      ),
      initialCode: '',
    ),
    CurriculumModule(
      id: 'm1',
      type: ModuleType.logicGrid,
      track: LanguageTrack.python,
      trackOrder: 1,
      title: 'Module 1: Sequential Steps',
      description: 'Learn basic movement commands to navigate the grid.',
      xpReward: 100,
      hint:
          'Count the grid squares carefully. You need exactly 3 right moves and 3 down moves.',
      config: LogicGridConfig(targetX: 3, targetY: 3, gridSize: 5),
      initialCode: 'move.right()\nmove.right()\n',
    ),
    CurriculumModule(
      id: 'm2',
      type: ModuleType.sqlTerminal,
      track: LanguageTrack.sql,
      trackOrder: 1,
      title: 'Module 2: Intro to SQL',
      description:
          'Question a crime database with SELECT and WHERE until one suspect is left.',
      xpReward: 250,
      hint:
          'Read the crime scene first: SELECT * FROM crime_scene. The witness describes a coat and a scar, so which suspects match both?',
      config: SqlTerminalConfig(
        table: 'users',
        schema: ['id (int)', 'username (str)', 'role (str)', 'password (str)'],
        instruction: "Find the password for the 'admin' user.",
        requiredSubstrings: ['select', 'from users', 'where', "role='admin'"],
      ),
      initialCode: 'SELECT * \nFROM crime_scene;',
    ),
    CurriculumModule(
      id: 'm3',
      type: ModuleType.rocketFlight,
      track: LanguageTrack.python,
      trackOrder: 2,
      title: 'Module 3: Aerospace Logic',
      description:
          'Use codeblocks to initiate preflight systems and achieve escape velocity.',
      xpReward: 400,
      hint:
          'Always run sys.preflight() BEFORE engine.start(). Then set throttle(100) to gain altitude!',
      config: RocketFlightConfig(targetAltitude: 100),
      initialCode: '# Construct your launch sequence here\n\n',
    ),
    CurriculumModule(
      id: 'm4',
      type: ModuleType.logicGrid,
      track: LanguageTrack.python,
      trackOrder: 3,
      title: 'Module 4: Backtrack Basics',
      description:
          'You start at the bottom-right corner. Retrace your steps with move.left() and move.up().',
      xpReward: 150,
      hint:
          'The flag is at the top-left. You need exactly 4 move.left() and 4 move.up() calls — in any order.',
      config: LogicGridConfig(
        playerX: 4,
        playerY: 4,
        targetX: 0,
        targetY: 0,
        gridSize: 5,
      ),
      initialCode:
          '# New commands unlocked: move.left() and move.up()\nmove.left()\n',
    ),
    CurriculumModule(
      id: 'm5',
      type: ModuleType.logicGrid,
      track: LanguageTrack.python,
      trackOrder: 4,
      title: 'Module 5: The Long Trek',
      description:
          'A bigger 7x7 frontier. Plan a longer route across the wilderness to the far corner.',
      xpReward: 200,
      hint:
          'The target sits at (6,6): six squares right and six squares down. Miscounting even one step strands you.',
      config: LogicGridConfig(targetX: 6, targetY: 6, gridSize: 7),
      initialCode: 'move.right()\nmove.right()\nmove.right()\n',
    ),
    CurriculumModule(
      id: 'm6',
      type: ModuleType.sqlTerminal,
      track: LanguageTrack.sql,
      trackOrder: 2,
      title: 'Module 6: Filtering 101',
      description:
          'Filter the crime reports by place and date until one theft is left.',
      xpReward: 300,
      hint:
          'The report has to match two things at once: the location and the date. Which keyword joins two conditions after WHERE?',
      config: SqlTerminalConfig(
        table: 'crime_scene',
        schema: [
          'id (int)',
          'date (int)',
          'type (str)',
          'location (str)',
          'description (str)',
        ],
        instruction:
            "Show the description of the crime at 'West Hollywood Records' on 19830715.",
        requiredSubstrings: [
          'select',
          'description',
          'from crime_scene',
          'where',
          "location='west hollywood records'",
          'and',
          'date=19830715',
        ],
        successLog: [
          'Connecting to db://west-hollywood-reports...',
          'Query accepted. Scanning 1,204 reports...',
          "[1 ROW RETURNED] 'A prized vinyl record was stolen. A witness saw a man with a red bandana.'",
          'Report found. Module Complete!',
        ],
      ),
      initialCode: 'SELECT * \nFROM crime_scene;',
    ),
    CurriculumModule(
      id: 'm7',
      type: ModuleType.rocketFlight,
      track: LanguageTrack.python,
      trackOrder: 5,
      title: 'Module 7: High Orbit',
      description:
          'Mission control needs a satellite parked at 250km. Sequence the launch and keep climbing.',
      xpReward: 350,
      hint:
          'Same drill: sys.preflight(), engine.start(), then stack throttle() calls. Each throttle(N) climbs N/5 km — reach 250.',
      config: RocketFlightConfig(targetAltitude: 250),
      initialCode: '# Park the satellite at 250km\nsys.preflight()\n',
    ),
    CurriculumModule(
      id: 'm8',
      type: ModuleType.logicGrid,
      track: LanguageTrack.python,
      trackOrder: 6,
      title: 'Module 8: Center Escape',
      description:
          'Dropped in the middle of a 6x6 grid, the extraction point is at the top-right. Mix your directions.',
      xpReward: 400,
      hint:
          'From (2,2), the flag at (5,0) needs 3 move.right() and 2 move.up() — up means y gets SMALLER.',
      config: LogicGridConfig(
        playerX: 2,
        playerY: 2,
        targetX: 5,
        targetY: 0,
        gridSize: 6,
      ),
      initialCode: '# You start mid-grid at (2,2)\n\n',
    ),
    CurriculumModule(
      id: 'm9',
      type: ModuleType.sqlTerminal,
      track: LanguageTrack.sql,
      trackOrder: 3,
      title: 'Module 9: Sorting Secrets',
      description:
          'Sort the marina sightings from latest to earliest to see who was there last.',
      xpReward: 450,
      hint:
          'The latest sighting has the largest time. Which clause sorts rows, and which word puts the largest value first?',
      config: SqlTerminalConfig(
        table: 'sightings',
        schema: ['id (int)', 'name (str)', 'seen_at (int)'],
        instruction:
            'Return all sightings, sorted by seen_at from latest to earliest.',
        requiredSubstrings: [
          'select',
          'from sightings',
          'order by seen_at',
          'desc',
        ],
        successLog: [
          'Connecting to db://coral-bay-marina...',
          'Query accepted. Sorting 88 sightings...',
          "[TOP ROW] name: 'Thomas Brown', seen_at: 198608140342",
          'Prime suspect identified. Module Complete!',
        ],
      ),
      initialCode: 'SELECT * \nFROM sightings;',
    ),
    CurriculumModule(
      id: 'm10',
      type: ModuleType.rocketFlight,
      track: LanguageTrack.python,
      trackOrder: 7,
      title: 'Module 10: Gravity Well',
      description:
          'A heavy payload and a hungry planet: fight your way out to 400km before fuel discipline slips.',
      xpReward: 500,
      hint:
          'The sequence never changes — preflight, start, throttle. Bigger throttle values climb faster, but every line costs score.',
      config: RocketFlightConfig(targetAltitude: 400),
      initialCode: '# Escape the gravity well: 400km\n\n',
    ),
    CurriculumModule(
      id: 'm11',
      type: ModuleType.logicGrid,
      track: LanguageTrack.python,
      trackOrder: 8,
      title: 'Module 11: The Grand Maze',
      description:
          'An 8x8 monster grid. Start at the top-right, finish at the bottom-left. No wrong turns.',
      xpReward: 550,
      hint:
          'From (7,0) to (0,7): seven move.left() and seven move.down(). Fourteen perfect steps.',
      config: LogicGridConfig(
        playerX: 7,
        playerY: 0,
        targetX: 0,
        targetY: 7,
        gridSize: 8,
      ),
      initialCode: '# The final navigation exam\n\n',
    ),
    CurriculumModule(
      id: 'm12',
      type: ModuleType.sqlTerminal,
      track: LanguageTrack.sql,
      trackOrder: 4,
      title: 'Module 12: Counting Heads',
      description:
          'Ops needs a headcount. Aggregate the player table instead of eyeballing it.',
      xpReward: 600,
      hint:
          'Use the COUNT( function: SELECT COUNT(*) FROM players gives one number instead of every row.',
      config: SqlTerminalConfig(
        table: 'players',
        schema: ['id (int)', 'username (str)', 'online (bool)'],
        instruction: 'Count how many players are registered on the platform.',
        requiredSubstrings: ['select', 'count(', 'from players'],
        successLog: [
          'Connecting to db://player-registry...',
          'Query accepted. Aggregating...',
          '[1 ROW RETURNED] count: 5,283',
          'Headcount delivered. Module Complete!',
        ],
      ),
      initialCode: 'SELECT username \nFROM players;',
    ),
    CurriculumModule(
      id: 'm13',
      type: ModuleType.rocketFlight,
      track: LanguageTrack.python,
      trackOrder: 9,
      title: 'Module 13: Escape Velocity',
      description:
          'The graduation flight: leave the planet for good. 600km, one flawless launch sequence.',
      xpReward: 700,
      hint:
          'Everything you know in one script: sys.preflight(), engine.start(), then enough throttle() to bank 600km of altitude.',
      config: RocketFlightConfig(targetAltitude: 600),
      initialCode: '# Final mission: 600km\n\n',
    ),
    // Additional Java- and SQL-track modules.
    CurriculumModule(
      id: 'j1',
      type: ModuleType.logicGrid,
      track: LanguageTrack.java,
      trackOrder: 1,
      title: 'Java Level 1: Variables & Method Calls',
      description:
          'Navigate the grid using precise Java-like sequential method calls.',
      xpReward: 100,
      hint:
          'Remember that Java uses semicolons. Direct the robot with 3 right moves and 3 down moves.',
      config: LogicGridConfig(targetX: 3, targetY: 3, gridSize: 5),
      initialCode: 'move.right();\nmove.right();\n',
    ),
    CurriculumModule(
      id: 'j2',
      type: ModuleType.sqlTerminal,
      track: LanguageTrack.sql,
      trackOrder: 5,
      title: 'SQL Level 5: Filtering with WHERE',
      description:
          'Filter records from database tables based on structured conditions.',
      xpReward: 250,
      hint:
          "Make sure you filter where grade is 'A'. Written exactly as: grade='A'",
      config: SqlTerminalConfig(
        table: 'students',
        schema: ['id (int)', 'name (str)', 'grade (str)'],
        instruction: "List the names of all students whose grade is 'A'.",
        requiredSubstrings: [
          'select',
          'name',
          'from students',
          'where',
          "grade='a'",
        ],
        successLog: [
          'Database search complete.',
          '[3 ROWS RETURNED] grade: \'A\'',
        ],
      ),
      initialCode: 'SELECT * FROM students;',
    ),
    CurriculumModule(
      id: 'j3',
      type: ModuleType.rocketFlight,
      track: LanguageTrack.java,
      trackOrder: 3,
      title: 'Java Level 3: Space Object Control',
      description:
          'Initiate systems and launch the spacecraft to 150km using object properties.',
      xpReward: 400,
      hint:
          'First call sys.preflight(); and engine.start();. Each throttle(N); climbs N/5 km, so work out what adds up to 150.',
      config: RocketFlightConfig(targetAltitude: 150),
      initialCode: 'sys.preflight();\nengine.start();\n',
    ),
    CurriculumModule(
      id: 'j4',
      type: ModuleType.logicGrid,
      track: LanguageTrack.java,
      trackOrder: 2,
      title: 'Java Level 2: For Loops',
      description:
          'Cross an 8x8 grid to the far corner using at most two move calls. Let for loops repeat them.',
      xpReward: 250,
      hint:
          'The flag is 7 right and 7 down. One for loop can count the moves to the right, and a second one the moves down.',
      config: LogicGridConfig(
        targetX: 7,
        targetY: 7,
        gridSize: 8,
        maxMoveCalls: 2,
      ),
      initialCode: '''
// Goal: (7,7). Use at most 2 move calls.
for (int i = 0; i < 3; i++) {
  move.right();
}
''',
    ),
    CurriculumModule(
      id: 'j5',
      type: ModuleType.logicGrid,
      track: LanguageTrack.java,
      trackOrder: 4,
      title: 'Java Level 4: While Loops',
      description:
          'Walk each corridor until a wall blocks the way, using at most three move calls. Let while loops do the checking.',
      xpReward: 450,
      hint:
          'Keep moving while the next square is free. When one while loop ends, the robot faces a wall: which way is open now?',
      config: LogicGridConfig(
        targetX: 7,
        targetY: 5,
        gridSize: 8,
        walls: {(5, 0), (5, 1), (3, 1), (3, 2), (3, 3), (3, 4), (4, 6)},
        maxMoveCalls: 3,
        requiredKeyword: 'while',
      ),
      initialCode: '''
// Goal: (7,5). Use at most 3 move calls.
// Sensors: move.canGoRight(), canGoDown(), canGoLeft(), canGoUp()
while (move.canGoRight()) {
  move.right();
}
''',
    ),
    CurriculumModule(
      id: 'j6',
      type: ModuleType.logicGrid,
      track: LanguageTrack.java,
      trackOrder: 5,
      title: 'Java Level 5: If / Else',
      description:
          'The staircase has uneven steps. Decide at every square whether to go right or down, using at most two move calls.',
      xpReward: 500,
      hint:
          'Put one if/else inside a loop. If the way right is free, what should the robot do? And if it is not?',
      config: LogicGridConfig(
        targetX: 7,
        targetY: 7,
        gridSize: 8,
        walls: {(3, 0), (3, 1), (6, 2), (7, 3), (7, 4), (7, 5)},
        maxMoveCalls: 2,
        requiredKeyword: 'if',
      ),
      initialCode: '''
// Goal: (7,7). Use at most 2 move calls.
for (int step = 0; step < 14; step++) {
  if (move.canGoRight()) {
    move.right();
  }
}
''',
    ),
  ];

  /// Returns a track in its explicit lesson order rather than relying on the
  /// declaration order of the mixed curriculum list above.
  static List<CurriculumModule> modulesForTrack(LanguageTrack track) {
    final trackModules = [
      for (final module in modules)
        if (module.track == track) module,
    ]..sort((a, b) => a.trackOrder.compareTo(b.trackOrder));
    return List.unmodifiable(trackModules);
  }

  /// A flattened curriculum grouped by the public track order.
  static List<CurriculumModule> get sortedModules => List.unmodifiable([
    for (final track in LanguageTrack.values) ...modulesForTrack(track),
  ]);

  static CurriculumModule byId(String id) =>
      modules.firstWhere((m) => m.id == id);

  /// Like [byId], but null for an ID this version of the app does not know.
  static CurriculumModule? tryById(String id) {
    for (final module in modules) {
      if (module.id == id) return module;
    }
    return null;
  }
}
