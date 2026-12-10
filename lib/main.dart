import 'dart:io';
import 'package:flutter/material.dart';
import 'package:adaptive_theme/adaptive_theme.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:gal/gal.dart'; 
import 'package:share_plus/share_plus.dart'; 
import 'package:path_provider/path_provider.dart'; // Needed for permanent storage
import 'package:wa_status_saver_new/ui/viewphotos.dart';

// WhatsApp Brand Colors
const Color waGreen = Color(0xFF25D366);
const Color waDarkGreen = Color(0xFF075E54);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MobileAds.instance.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AdaptiveTheme(
      light: ThemeData(
        brightness: Brightness.light,
        primaryColor: waDarkGreen,
        colorScheme: ColorScheme.fromSwatch().copyWith(
          primary: waDarkGreen,
          secondary: waGreen,
        ),
        appBarTheme: const AppBarTheme(backgroundColor: waDarkGreen, foregroundColor: Colors.white),
      ),
      dark: ThemeData(
        brightness: Brightness.dark,
        primaryColor: waDarkGreen,
        colorScheme: ColorScheme.fromSwatch(brightness: Brightness.dark).copyWith(
          primary: waDarkGreen,
          secondary: waGreen,
        ),
        appBarTheme: const AppBarTheme(backgroundColor: waDarkGreen, foregroundColor: Colors.white),
      ),
      initial: AdaptiveThemeMode.light,
      builder: (theme, darkTheme) => MaterialApp(
        title: 'WA Status Saver',
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: darkTheme,
        home: const SplashScreen(),
      ),
    );
  }
}

// --- SPLASH SCREEN ---
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const MainNavigationScreen()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: waDarkGreen,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: const Icon(Icons.download_rounded, size: 80, color: waGreen),
            ),
            const SizedBox(height: 24),
            const Text('Status Saver', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 40),
            const CircularProgressIndicator(color: waGreen),
          ],
        ),
      ),
    );
  }
}

// --- MAIN NAVIGATION (Bottom Tabs) ---
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});
  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  // We use a key to force refresh the SavedStatusScreen when we switch to it
  final GlobalKey<SavedStatusScreenState> _savedScreenKey = GlobalKey<SavedStatusScreenState>();

  @override
  Widget build(BuildContext context) {
    final List<Widget> _pages = [
      const RecentStatusScreen(),
      SavedStatusScreen(key: _savedScreenKey),
      const ToolsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: waDarkGreen,
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          setState(() => _currentIndex = index);
          // If the user switches to the Saved tab, tell it to refresh the list
          if (index == 1) {
            _savedScreenKey.currentState?.loadSavedFiles();
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.update), label: 'Recent'),
          BottomNavigationBarItem(icon: Icon(Icons.download_done), label: 'Saved'),
          BottomNavigationBarItem(icon: Icon(Icons.build), label: 'Tools'),
        ],
      ),
    );
  }
}

// --- TAB 1: RECENT STATUSES ---
class RecentStatusScreen extends StatefulWidget {
  const RecentStatusScreen({super.key});
  @override
  State<RecentStatusScreen> createState() => _RecentStatusScreenState();
}

class _RecentStatusScreenState extends State<RecentStatusScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  List<AssetEntity> imageAssets = [];
  List<AssetEntity> videoAssets = [];
  bool isLoading = true;
  bool hasPermission = false;

  BannerAd? _bannerAd;
  bool _isBannerLoaded = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addObserver(this);
    _loadBannerAd();
    _requestPermissionsAndLoad();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && hasPermission) {
      _loadStatuses();
    }
  }

  void _loadBannerAd() {
    _bannerAd = BannerAd(
      adUnitId: 'ca-app-pub-3940256099942544/6300978111', // TEST ID
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => setState(() => _isBannerLoaded = true),
        onAdFailedToLoad: (ad, err) {
          ad.dispose();
          debugPrint('Ad failed to load: $err');
        },
      ),
    )..load();
  }

  Future<void> _requestPermissionsAndLoad() async {
    final PermissionState ps = await PhotoManager.requestPermissionExtend();
    if (ps.isAuth || ps.hasAccess) {
      hasPermission = true;
      await _loadStatuses();
    } else {
      setState(() => isLoading = false);
    }
  }

  Future<void> _loadStatuses() async {
    if (imageAssets.isEmpty && videoAssets.isEmpty) {
      setState(() => isLoading = true);
    }

    List<AssetEntity> tempImages = [];
    List<AssetEntity> tempVideos = [];

    try {
      final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        onlyAll: true,
      );

      if (paths.isNotEmpty) {
        final allMedia = await paths[0].getAssetListRange(start: 0, end: 2000);
        
        for (var asset in allMedia) {
          String path = asset.relativePath?.toLowerCase() ?? "";
          if (path.contains(".statuses") || path.contains("whatsapp")) {
             if (asset.type == AssetType.image) tempImages.add(asset);
             else if (asset.type == AssetType.video) tempVideos.add(asset);
          }
        }
      }
    } catch (e) {
      debugPrint("Error loading files: $e");
    }

    tempImages.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
    tempVideos.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));

    setState(() {
      imageAssets = tempImages;
      videoAssets = tempVideos;
      isLoading = false;
    });
  }

  // SAVE LOGIC: Saves to Gallery AND App Folder
  Future<void> _quickSave(AssetEntity asset) async {
    try {
      final file = await asset.file;
      if (file == null) return;
      
      // 1. Save to Phone Gallery
      if (asset.type == AssetType.video) {
        await Gal.putVideo(file.path);
      } else {
        await Gal.putImage(file.path);
      }

      // 2. Copy to App's Permanent Folder
      final appDir = await getApplicationDocumentsDirectory();
      final savedDir = Directory('${appDir.path}/Saved_Statuses');
      if (!await savedDir.exists()) {
        await savedDir.create(recursive: true);
      }
      
      final String fileName = file.path.split('/').last;
      final String newPath = '${savedDir.path}/$fileName';
      await file.copy(newPath);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saved to App & Gallery!'), backgroundColor: waGreen),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _quickShare(AssetEntity asset) async {
    final file = await asset.file;
    if (file != null) {
      Share.shareXFiles([XFile(file.path)], text: 'Check out this status!');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recent Statuses'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.image), text: 'Images'),
            Tab(icon: Icon(Icons.video_library), text: 'Videos'),
          ],
        ),
        actions: [
          if (hasPermission)
            IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _loadStatuses),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator(color: waGreen))
                : !hasPermission
                    ? _buildPermissionPrompt()
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildAssetGrid(imageAssets, false),
                          _buildAssetGrid(videoAssets, true),
                        ],
                      ),
          ),
          if (_isBannerLoaded && _bannerAd != null)
            SizedBox(
              width: _bannerAd!.size.width.toDouble(),
              height: _bannerAd!.size.height.toDouble(),
              child: AdWidget(ad: _bannerAd!),
            ),
        ],
      ),
    );
  }

  Widget _buildPermissionPrompt() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.photo_library, size: 80, color: waGreen),
            const SizedBox(height: 24),
            const Text('Permission Required', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            const Text('Please allow access to photos and videos to find your WhatsApp statuses.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _requestPermissionsAndLoad,
              icon: const Icon(Icons.check),
              label: const Text('Allow Access'),
              style: ElevatedButton.styleFrom(backgroundColor: waGreen, foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssetGrid(List<AssetEntity> assets, bool isVideo) {
    if (assets.isEmpty) return const Center(child: Text('No statuses found.'));
    
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2, 
        crossAxisSpacing: 8, 
        mainAxisSpacing: 8, 
        childAspectRatio: 0.75, 
      ),
      itemCount: assets.length,
      itemBuilder: (context, index) {
        final asset = assets[index];
        return FutureBuilder<File?>(
          future: asset.file,
          builder: (context, snapshot) {
            if (!snapshot.hasData || snapshot.data == null) {
              return Container(
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(12),
                ),
              );
            }
            final file = snapshot.data!;
            
            return GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ViewPhotos(imgPath: file.path))),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.black12,
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            isVideo 
                                ? const Center(child: Icon(Icons.play_circle_fill, color: waGreen, size: 54))
                                : Image.file(file, fit: BoxFit.cover),
                            if (isVideo) Container(color: Colors.black26),
                          ],
                        ),
                      ),
                    ),
                    
                    // Mini Action Bar
                    Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.download_rounded, color: waDarkGreen, size: 22),
                            onPressed: () => _quickSave(asset),
                            tooltip: 'Save',
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(8),
                          ),
                          IconButton(
                            icon: const Icon(Icons.share_rounded, color: waDarkGreen, size: 22),
                            onPressed: () => _quickShare(asset),
                            tooltip: 'Share',
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(8),
                          ),
                          IconButton(
                            icon: const Icon(Icons.reply_rounded, color: waDarkGreen, size: 22),
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Repost coming soon!')),
                              );
                            },
                            tooltip: 'Repost',
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(8),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// --- TAB 2: SAVED STATUSES (NOW FULLY FUNCTIONAL) ---
class SavedStatusScreen extends StatefulWidget {
  const SavedStatusScreen({super.key});

  @override
  State<SavedStatusScreen> createState() => SavedStatusScreenState();
}

class SavedStatusScreenState extends State<SavedStatusScreen> {
  List<File> savedFiles = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadSavedFiles();
  }

  // Function to read the permanent folder
  Future<void> loadSavedFiles() async {
    setState(() => isLoading = true);
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final savedDir = Directory('${appDir.path}/Saved_Statuses');
      
      if (await savedDir.exists()) {
        final files = savedDir.listSync().whereType<File>().toList();
        // Sort by newest first
        files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
        setState(() {
          savedFiles = files;
          isLoading = false;
        });
      } else {
        setState(() {
          savedFiles = [];
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Files'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: loadSavedFiles,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: waGreen))
          : savedFiles.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.download_done, size: 80, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No saved statuses yet.', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: savedFiles.length,
                  itemBuilder: (context, index) {
                    final file = savedFiles[index];
                    final isVideo = file.path.toLowerCase().endsWith('.mp4') ||
                        file.path.toLowerCase().endsWith('.mkv') ||
                        file.path.toLowerCase().endsWith('.3gp');

                    return GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ViewPhotos(imgPath: file.path))),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.grey[300],
                          image: !isVideo ? DecorationImage(image: FileImage(file), fit: BoxFit.cover) : null,
                        ),
                        child: isVideo
                            ? const Stack(
                                alignment: Alignment.center, 
                                children: [Icon(Icons.play_circle_fill, color: waGreen, size: 54)]
                              )
                            : null,
                      ),
                    );
                  },
                ),
    );
  }
}

// --- TAB 3: TOOLS & MENU ---
class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tools')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildToolCard(
            icon: Icons.chat,
            title: 'Direct Chat',
            subtitle: 'Chat on WhatsApp without saving number',
            color: waGreen,
            onTap: () async {
              final Uri whatsappUrl = Uri.parse("https://wa.me/254700000000?text=Hello");
              if (await canLaunchUrl(whatsappUrl)) {
                await launchUrl(whatsappUrl, mode: LaunchMode.externalApplication);
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not launch WhatsApp')),
                  );
                }
              }
            },
          ),
          _buildToolCard(
            icon: Icons.help_outline,
            title: 'How to Use',
            subtitle: 'Learn how to save statuses',
            color: Colors.blue,
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('How to Use'),
                  content: const Text(
                    "1. Open WhatsApp and view a status.\n"
                    "2. Come back to this app.\n"
                    "3. The app will automatically load the new status.\n"
                    "4. Tap the Download icon directly on the image to save it."
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Got it'),
                    )
                  ],
                ),
              );
            },
          ),
          _buildToolCard(
            icon: Icons.share,
            title: 'Share App',
            subtitle: 'Tell your friends about Status Saver',
            color: Colors.orange,
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Share App feature coming soon!')),
              );
            },
          ),
          _buildToolCard(
            icon: Icons.privacy_tip,
            title: 'Privacy Policy',
            subtitle: 'Read our data policy',
            color: Colors.purple,
            onTap: () async {
              final Uri policyUrl = Uri.parse("https://www.termsfeed.com/privacy-policy/");
              if (await canLaunchUrl(policyUrl)) {
                await launchUrl(policyUrl, mode: LaunchMode.externalApplication);
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not launch Privacy Policy URL')),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildToolCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.2),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}