import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  runApp(const AnichinApp());
}

const String baseUrl = 'https://anichin.moe';

Future<String> fetchText(String url) async {
  final response = await http.get(Uri.parse(url), headers: {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36',
  });
  if (response.statusCode != 200) {
    throw Exception('Failed to load $url: ${response.statusCode}');
  }
  return response.body;
}

List<SeriesCard> parseSeriesList(String html) {
  final document = parse(html);
  final articles = document.querySelectorAll('article.bs');
  return articles.map((article) {
    final link = article.querySelector('a[itemprop="url"]') ??
        article.querySelector('a');
    final title = (link?.attributes['title'] ?? '').trim();
    final url = link?.attributes['href'] ?? '';
    final kind = (article.querySelector('.typez')?.text ?? '').trim();
    final status = (article.querySelector('.bt .epx')?.text ?? '').trim();
    return SeriesCard(
      title: title.isNotEmpty
          ? title
          : (article.querySelector('h2')?.text ?? 'Unknown').trim(),
      url: url.isEmpty
          ? baseUrl
          : (url.startsWith('http') ? url : '$baseUrl$url'),
      kind: kind,
      status: status,
    );
  }).toList();
}

List<String> parseGenres(String html) {
  final document = parse(html);
  return document
      .querySelectorAll('.genxed a')
      .map((a) => a.text.trim())
      .where((t) => t.isNotEmpty)
      .toList();
}

String? parseSynopsis(String html) {
  final document = parse(html);
  final desc = document.querySelector('.desc');
  if (desc == null) return null;
  return desc.text.replaceAll(RegExp(r'\s+'), ' ').trim();
}

class EpisodeLink {
  final String label;
  final String url;
  EpisodeLink(this.label, this.url);
}

List<EpisodeLink> parseEpisodes(String html) {
  final document = parse(html);
  final list = document.querySelector('.eplister ul');
  if (list == null) return [];
  final episodes = <EpisodeLink>[];
  for (final li in list.querySelectorAll('li')) {
    final a = li.querySelector('a');
    final href = a?.attributes['href'] ?? '';
    final num = (li.querySelector('.epl-num')?.text ?? '').trim();
    final title = (li.querySelector('.epl-title')?.text ?? '').trim();
    final label = title.isNotEmpty ? '$num · $title' : num;
    if (label.isEmpty || href.isEmpty) continue;
    final url = href.startsWith('http') ? href : '$baseUrl$href';
    episodes.add(EpisodeLink(label, url));
  }
  return episodes;
}

class SeriesCard {
  final String title;
  final String url;
  final String kind;
  final String status;

  SeriesCard({
    required this.title,
    required this.url,
    required this.kind,
    required this.status,
  });
}

class AnichinApp extends StatelessWidget {
  const AnichinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Anichin Donghua Browser',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blueGrey),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<SeriesCard>> _seriesFuture;
  String _statusFilter = 'All';
  String _kindFilter = 'All';
  String _orderFilter = 'Default';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _seriesFuture = _loadSeries();
  }

  Future<List<SeriesCard>> _loadSeries() async {
    final statusVal = _statusFilter == 'All' ? '' : _statusFilter.toLowerCase();
    final kindVal = _kindFilter == 'All' ? '' : _kindFilter.toLowerCase();
    final orderVal = _orderFilter == 'Default' ? '' : _orderFilter.toLowerCase();

    final url = Uri.parse('$baseUrl/anime/').replace(queryParameters: {
      if (statusVal.isNotEmpty) 'status': statusVal,
      if (kindVal.isNotEmpty) 'type': kindVal,
      if (orderVal.isNotEmpty) 'order': orderVal,
    }).toString();

    // Retry a few times: DNS may not be ready right after device boot.
    Object? lastError;
    for (var attempt = 0; attempt < 6; attempt++) {
      try {
        final text = await fetchText(url);
        return parseSeriesList(text);
      } catch (e) {
        lastError = e;
        await Future.delayed(const Duration(seconds: 2));
      }
    }
    throw lastError ?? Exception('Gagal memuat data');
  }

  void _refreshSeries() {
    setState(() {
      _seriesFuture = _loadSeries();
    });
  }

  void _openDetail(SeriesCard series) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AnichinDetailPage(series: series)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anichin — Donghua Catalog'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshSeries,
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.blueGrey),
              child: Text(
                'Anichin Browser',
                style: TextStyle(color: Colors.white, fontSize: 24),
              ),
            ),
            ListTile(
              title: const Text('Status'),
              subtitle: Text(_statusFilter),
              onTap: () => _pickOption(
                'Status',
                const ['All', 'Ongoing', 'Completed'],
                _statusFilter,
                (v) => setState(() {
                  _statusFilter = v;
                  _refreshSeries();
                }),
              ),
            ),
            ListTile(
              title: const Text('Type'),
              subtitle: Text(_kindFilter),
              onTap: () => _pickOption(
                'Type',
                const ['All', 'Donghua', 'Movie'],
                _kindFilter,
                (v) => setState(() {
                  _kindFilter = v;
                  _refreshSeries();
                }),
              ),
            ),
            ListTile(
              title: const Text('Order'),
              subtitle: Text(_orderFilter),
              onTap: () => _pickOption(
                'Order',
                const ['Default', 'Update', 'Popular', 'Rating', 'Added'],
                _orderFilter,
                (v) => setState(() {
                  _orderFilter = v;
                  _refreshSeries();
                }),
              ),
            ),
            const AboutListTile(
              applicationName: 'Anichin',
              applicationLegalese: '© 2026 Anichin',
              child: Text('About'),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Cari series...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<SeriesCard>>(
              future: _seriesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Gagal memuat: ${snapshot.error}'),
                    ),
                  );
                }
                final all = snapshot.data ?? const <SeriesCard>[];
                final series = all
                    .where((s) => _searchQuery.isEmpty ||
                        s.title
                            .toLowerCase()
                            .contains(_searchQuery.toLowerCase()))
                    .toList();
                if (series.isEmpty) {
                  return const Center(child: Text('Tidak ada series.'));
                }
                return ListView.builder(
                  itemCount: series.length,
                  itemBuilder: (context, index) {
                    final item = series[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      child: ListTile(
                        title: Text(item.title),
                        subtitle: Text(
                            '${item.kind} • ${item.status}'.trim()),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openDetail(item),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _pickOption(String title, List<String> options, String current,
      ValueChanged<String> onSelected) {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(title),
        children: options
            .map((o) => SimpleDialogOption(
                  onPressed: () {
                    Navigator.pop(context);
                    onSelected(o);
                  },
                  child: Text(
                    o,
                    style: TextStyle(
                      fontWeight:
                          o == current ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ))
            .toList(),
      ),
    );
  }
}

class AnichinDetailPage extends StatefulWidget {
  final SeriesCard series;

  const AnichinDetailPage({required this.series, super.key});

  @override
  State<AnichinDetailPage> createState() => _AnichinDetailPageState();
}

class _AnichinDetailPageState extends State<AnichinDetailPage> {
  late Future<Map<String, dynamic>> _detailFuture;

  @override
  void initState() {
    super.initState();
    _detailFuture = _loadDetail();
  }

  Future<Map<String, dynamic>> _loadDetail() async {
    final html = await fetchText(widget.series.url);
    return {
      'genres': parseGenres(html),
      'synopsis': parseSynopsis(html),
      'episodes': parseEpisodes(html),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.series.title)),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _detailFuture,
        builder: (context, snapshot) {
          final info = snapshot.data;
          final episodes =
              (info?['episodes'] as List<EpisodeLink>?) ?? const <EpisodeLink>[];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '${widget.series.kind} • ${widget.series.status}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              if (info?['genres'] is List &&
                  (info!['genres'] as List).isNotEmpty) ...[
                const Text('Genres',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: (info['genres'] as List)
                      .map((g) => Chip(label: Text(g.toString())))
                      .toList(),
                ),
                const SizedBox(height: 12),
              ],
              const Text('Synopsis',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                (info?['synopsis'] as String?) ??
                    (snapshot.connectionState == ConnectionState.waiting
                        ? 'Memuat...'
                        : 'Tidak ada deskripsi.'),
              ),
              const SizedBox(height: 16),
              const Text('Episode',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (snapshot.hasError)
                Text('Gagal memuat detail: ${snapshot.error}')
              else if (episodes.isEmpty)
                const Text('Belum ada episode.')
              else
                ...episodes.map((e) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.play_circle_outline),
                      title: Text(e.label),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EpisodePlayerPage(
                            title: e.label,
                            url: e.url,
                          ),
                        ),
                      ),
                    )),
            ],
          );
        },
      ),
    );
  }
}

class EpisodePlayerPage extends StatefulWidget {
  final String title;
  final String url;

  const EpisodePlayerPage({required this.title, required this.url, super.key});

  @override
  State<EpisodePlayerPage> createState() => _EpisodePlayerPageState();
}

class _EpisodePlayerPageState extends State<EpisodePlayerPage> {
  late final WebViewController _controller;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => setState(() => _loading = false),
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
