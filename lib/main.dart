import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

late SharedPreferences sp;
const g = 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/';
final base = [
  {'t': 'Big Buck Bunny', 'u': '${g}BigBuckBunny.mp4'},
  {'t': 'Sintel', 'u': '${g}Sintel.mp4'},
  {'t': 'Tears of Steel', 'u': '${g}TearsOfSteel.mp4'},
  {'t': 'Elephants Dream', 'u': '${g}ElephantsDream.mp4'},
];

List<Map<String, String>> allMovies() {
  final c = (jsonDecode(sp.getString('custom') ?? '[]') as List)
      .map((e) => Map<String, String>.from(e))
      .toList();
  return [...base.map((e) => Map<String, String>.from(e)), ...c];
}

List<String> getList(String k) => List<String>.from(sp.getStringList(k) ?? []);
void addTo(String k, String v) {
  if (v.trim().isEmpty) return;
  final l = getList(k)..remove(v)..insert(0, v);
  sp.setStringList(k, l.take(30).toList());
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  sp = await SharedPreferences.getInstance();
  runApp(MaterialApp(
    title: 'Movie App',
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true)
        .copyWith(colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange, brightness: Brightness.dark)),
    home: sp.getString('user') == null ? const Login() : const Home(),
  ));
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LS();
}

class _LS extends State<Login> {
  final e = TextEditingController(), p = TextEditingController();
  String msg = '';
  Map get users => jsonDecode(sp.getString('users') ?? '{}');
  void go() => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Home()));
  void login() {
    if (users[e.text.trim()] == p.text) {
      sp.setString('user', e.text.trim());
      go();
    } else {
      setState(() => msg = 'Email ya password galat hai');
    }
  }

  void signup() {
    final u = users;
    if (e.text.trim().isEmpty || p.text.length < 4) {
      setState(() => msg = 'Email daalo aur password kam se kam 4 akshar ka');
      return;
    }
    u[e.text.trim()] = p.text;
    sp.setString('users', jsonEncode(u));
    sp.setString('user', e.text.trim());
    go();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: SingleChildScrollView(
              child: Column(children: [
                const Text('Movie App', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                const SizedBox(height: 24),
                TextField(controller: e, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: p, obscureText: true, decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                Text(msg, style: const TextStyle(color: Colors.redAccent)),
                const SizedBox(height: 8),
                SizedBox(width: double.infinity, child: FilledButton(onPressed: login, child: const Text('Login'))),
                TextButton(onPressed: signup, child: const Text('Naya account banao')),
              ]),
            ),
          ),
        ),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HS();
}

class _HS extends State<Home> {
  int i = 0;
  @override
  Widget build(BuildContext c) {
    final pages = [const MoviesTab(), const SearchTab(), const HistoryTab(), const SettingsTab()];
    return Scaffold(
      body: SafeArea(child: pages[i]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: i,
        onDestinationSelected: (v) => setState(() => i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.movie), label: 'Movies'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

Widget tile(BuildContext c, Map<String, String> m) => ListTile(
      leading: const Icon(Icons.play_circle_fill, size: 36),
      title: Text(m['t']!),
      onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => Player(m))),
    );

class MoviesTab extends StatefulWidget {
  const MoviesTab({super.key});
  @override
  State<MoviesTab> createState() => _MT();
}

class _MT extends State<MoviesTab> {
  void add() {
    final t = TextEditingController(), u = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Movie add karo'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: t, decoration: const InputDecoration(labelText: 'Naam')),
          TextField(controller: u, decoration: const InputDecoration(labelText: 'Video link (mp4)')),
        ]),
        actions: [
          TextButton(
            onPressed: () {
              final l = (jsonDecode(sp.getString('custom') ?? '[]') as List);
              l.add({'t': t.text, 'u': u.text});
              sp.setString('custom', jsonEncode(l));
              Navigator.pop(context);
              setState(() {});
            },
            child: const Text('Save'),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('Movies')),
        floatingActionButton: FloatingActionButton(onPressed: add, child: const Icon(Icons.add)),
        body: ListView(children: [for (final m in allMovies()) tile(c, m)]),
      );
}

class Player extends StatefulWidget {
  final Map<String, String> m;
  const Player(this.m, {super.key});
  @override
  State<Player> createState() => _PS();
}

class _PS extends State<Player> {
  late VideoPlayerController v;
  ChewieController? ch;
  bool err = false;
  @override
  void initState() {
    super.initState();
    addTo('history', widget.m['t']!);
    v = VideoPlayerController.networkUrl(Uri.parse(widget.m['u']!));
    v.initialize().then((_) {
      if (mounted) setState(() => ch = ChewieController(videoPlayerController: v, autoPlay: true, aspectRatio: v.value.aspectRatio));
    }).catchError((_) {
      if (mounted) setState(() => err = true);
    });
  }

  @override
  void dispose() {
    ch?.dispose();
    v.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: Text(widget.m['t']!), actions: [
          IconButton(
            icon: const Icon(Icons.download),
            tooltip: 'Download',
            onPressed: () => launchUrl(Uri.parse(widget.m['u']!), mode: LaunchMode.externalApplication),
          )
        ]),
        body: Center(
          child: err
              ? const Text('Video nahi chala. Link check karo.')
              : ch == null
                  ? const CircularProgressIndicator()
                  : Chewie(controller: ch!),
        ),
      );
}

class SearchTab extends StatefulWidget {
  const SearchTab({super.key});
  @override
  State<SearchTab> createState() => _ST();
}

class _ST extends State<SearchTab> {
  final q = TextEditingController();
  final stt = SpeechToText();
  Future<void> mic() async {
    if (await stt.initialize()) {
      stt.listen(onResult: (r) {
        setState(() => q.text = r.recognizedWords);
        if (r.finalResult) addTo('searches', r.recognizedWords);
      });
    }
  }

  Future<void> cam() async {
    final r = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const Scan()));
    if (r != null) {
      setState(() => q.text = r);
      addTo('searches', r);
    }
  }

  @override
  Widget build(BuildContext c) {
    final t = q.text.toLowerCase();
    final res = t.isEmpty ? <Map<String, String>>[] : allMovies().where((m) => m['t']!.toLowerCase().contains(t)).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          controller: q,
          onChanged: (_) => setState(() {}),
          onSubmitted: (v) {
            addTo('searches', v);
            setState(() {});
          },
          decoration: InputDecoration(
            hintText: 'Movie dhundo',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.mic), onPressed: mic),
              IconButton(icon: const Icon(Icons.photo_camera), onPressed: cam),
            ]),
          ),
        ),
      ),
      if (t.isEmpty)
        Expanded(
          child: ListView(children: [
            if (getList('searches').isEmpty) const ListTile(title: Text('Abhi koi search nahi')),
            for (final s in getList('searches'))
              ListTile(leading: const Icon(Icons.history), title: Text(s), onTap: () => setState(() => q.text = s)),
          ]),
        )
      else
        Expanded(
          child: res.isEmpty
              ? const Center(child: Text('Kuch nahi mila'))
              : ListView(children: [for (final m in res) tile(c, m)]),
        ),
    ]);
  }
}

class Scan extends StatefulWidget {
  const Scan({super.key});
  @override
  State<Scan> createState() => _SC();
}

class _SC extends State<Scan> {
  bool done = false;
  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('QR / barcode scan karo')),
        body: MobileScanner(onDetect: (cap) {
          final v = cap.barcodes.isEmpty ? null : cap.barcodes.first.rawValue;
          if (v != null && !done) {
            done = true;
            Navigator.pop(context, v);
          }
        }),
      );
}

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});
  @override
  State<HistoryTab> createState() => _HT();
}

class _HT extends State<HistoryTab> {
  @override
  Widget build(BuildContext c) {
    final h = getList('history');
    return Scaffold(
      appBar: AppBar(title: const Text('History'), actions: [
        IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () {
              sp.remove('history');
              setState(() {});
            })
      ]),
      body: h.isEmpty
          ? const Center(child: Text('Abhi kuch nahi dekha'))
          : ListView(children: [
              for (final t in h)
                if (allMovies().any((m) => m['t'] == t)) tile(c, allMovies().firstWhere((m) => m['t'] == t))
            ]),
    );
  }
}

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});
  @override
  Widget build(BuildContext c) {
    void snack(String s) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(s)));
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(children: [
        ListTile(leading: const Icon(Icons.person), title: Text(sp.getString('user') ?? '')),
        ListTile(
            leading: const Icon(Icons.delete_sweep),
            title: const Text('Watch history saaf karo'),
            onTap: () {
              sp.remove('history');
              snack('History saaf');
            }),
        ListTile(
            leading: const Icon(Icons.manage_search),
            title: const Text('Search history saaf karo'),
            onTap: () {
              sp.remove('searches');
              snack('Search history saaf');
            }),
        ListTile(
            leading: const Icon(Icons.movie_filter),
            title: const Text('Meri jodi hui movies hatao'),
            onTap: () {
              sp.remove('custom');
              snack('Hata di');
            }),
        ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Logout'),
            onTap: () {
              sp.remove('user');
              Navigator.pushAndRemoveUntil(c, MaterialPageRoute(builder: (_) => const Login()), (_) => false);
            }),
      ]),
    );
  }
}
