// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Get available cameras
  final cameras = await availableCameras();
  final firstCamera = cameras.first;

  runApp(FishIdentifierApp(camera: firstCamera));
}

class FishIdentifierApp extends StatelessWidget {
  final CameraDescription camera;

  const FishIdentifierApp({super.key, required this.camera});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fish Identifier',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: MainScreen(camera: camera),
    );
  }
}

class MainScreen extends StatefulWidget {
  final CameraDescription camera;

  const MainScreen({super.key, required this.camera});

  @override
  MainScreenState createState() => MainScreenState();
}

class MainScreenState extends State<MainScreen> {
  String _result = 'Tap the scan button to identify a fish';
  String _detailedDescription = '';
  bool _isLoading = false;
  File? _capturedImage;
  List<Map<String, dynamic>> _identificationResults = [];

  // API Keys (In production, use secure storage or backend)
  final String _googleCloudVisionApiKey =
      'AIzaSyA3sEpk2g797LAnIDcIMFX1H_g9XBVwbQI';
  final String _deepSeekApiKey =
      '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';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fish Identifier'),
        backgroundColor: Colors.blue[700],
        actions: [
          if (_identificationResults.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: _showAllResults,
            ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_capturedImage != null)
                Container(
                  height: 200,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(_capturedImage!, fit: BoxFit.cover),
                  ),
                ),
              const Icon(Icons.photo_camera, size: 100, color: Colors.blue),
              const SizedBox(height: 30),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  _result,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    color: _isLoading ? Colors.grey : Colors.black,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (_detailedDescription.isNotEmpty)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        "Top Match: ${_identificationResults.isNotEmpty ? _identificationResults[0]['name'] : ''}",
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _detailedDescription,
                        textAlign: TextAlign.left,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.black87,
                        ),
                      ),
                      if (_identificationResults.length > 1)
                        TextButton(
                          onPressed: _showAllResults,
                          child: const Text('View other possible matches'),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 40),
              if (_isLoading)
                const Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'Identifying fish...',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  ],
                )
              else
                ElevatedButton.icon(
                  onPressed: _openCamera,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Scan Fish'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[700],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 15,
                    ),
                    textStyle: const TextStyle(fontSize: 18),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCamera() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CameraScreen(
          camera: widget.camera,
          onImageCaptured: (file) async {
            setState(() {
              _capturedImage = file;
              _isLoading = true;
            });

            // Identify the fish
            await identifyFish(file);
          },
        ),
      ),
    );
  }

  void _showAllResults() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Identification Results'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _identificationResults.length,
              itemBuilder: (BuildContext context, int index) {
                final result = _identificationResults[index];
                return ExpansionTile(
                  title: Text(
                    '${result['name']} (${(result['confidence'] * 100).toStringAsFixed(1)}% confidence)',
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(result['description']),
                    ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Future<void> identifyFish(File imageFile) async {
    setState(() {
      _capturedImage = imageFile;
      _isLoading = true;
      _identificationResults = [];
    });

    try {
      // Preprocess the image for better identification
      final processedImage = await _preprocessImage(imageFile);

      // Get identification from Google Cloud Vision API
      final results = await _identifyWithGoogleVision(processedImage);

      // Get detailed descriptions for top results
      final List<Map<String, dynamic>> detailedResults = [];

      for (var result in results.take(3)) {
        // Top 3 results
        final description = await _getFishDescription(result['name']);
        detailedResults.add({
          'name': result['name'],
          'confidence': result['confidence'],
          'description': description,
        });
      }

      setState(() {
        _identificationResults = detailedResults;
        if (_identificationResults.isNotEmpty) {
          _result = "Top match: ${_identificationResults[0]['name']}";
          _detailedDescription = _identificationResults[0]['description'];
        } else {
          _result = "Could not identify any fish. Try again.";
          _detailedDescription = '';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _result = "Error identifying fish. Please try again.";
        _detailedDescription = '';
        _isLoading = false;
      });
    }
  }

  Future<File> _preprocessImage(File originalImage) async {
    try {
      // Use the image package to enhance the image
      final imageBytes = await originalImage.readAsBytes();
      final image = img.decodeImage(imageBytes);

      if (image == null) return originalImage;

      // Apply enhancements (adjust based on typical fishing environments)
      img.grayscale(image);
      img.adjustColor(image, contrast: 1.2);

      // Save processed image
      final directory = await getTemporaryDirectory();
      final String processedPath =
          '${directory.path}/processed_fish_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(processedPath).writeAsBytes(img.encodeJpg(image));

      return File(processedPath);
    } catch (e) {
      if (kDebugMode) {
        print('Image preprocessing error: $e');
      }
      return originalImage;
    }
  }

  // Enhanced Google Cloud Vision API Integration
  Future<List<Map<String, dynamic>>> _identifyWithGoogleVision(
    File imageFile,
  ) async {
    try {
      // Convert image to base64
      final bytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(bytes);

      // Prepare enhanced request
      final response = await http.post(
        Uri.parse(
          'https://vision.googleapis.com/v1/images:annotate?key=$_googleCloudVisionApiKey',
        ),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'requests': [
            {
              'image': {'content': base64Image},
              'features': [
                {'type': 'LABEL_DETECTION', 'maxResults': 15},
                {'type': 'OBJECT_LOCALIZATION', 'maxResults': 5},
                {'type': 'WEB_DETECTION', 'maxResults': 10},
              ],
              'imageContext': {
                'cropHintsParams': {
                  'aspectRatios': [1.0, 0.75, 1.33],
                },
              },
            },
          ],
        }),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        // Extract fish names from all detection methods
        final List<Map<String, dynamic>> allResults = [];

        // Check object localization first (most specific)
        if (responseData['responses'] != null &&
            responseData['responses'].isNotEmpty &&
            responseData['responses'][0]['localizedObjectAnnotations'] !=
                null) {
          final objects =
              responseData['responses'][0]['localizedObjectAnnotations']
                  as List<dynamic>;

          for (var obj in objects) {
            final name = obj['name'].toString().toLowerCase();
            final score = obj['score'] as double;

            if ((name.contains('fish') || _isLikelyFishName(name)) &&
                score > 0.6) {
              allResults.add({
                'name': _formatFishName(obj['name']),
                'confidence': score,
                'source': 'object_detection',
              });
            }
          }
        }

        // Check label detection
        if (responseData['responses'][0]['labelAnnotations'] != null) {
          final labels =
              responseData['responses'][0]['labelAnnotations'] as List<dynamic>;

          for (var label in labels) {
            final text = label['description'].toString().toLowerCase();
            final score = label['score'] as double;

            if ((text.contains('fish') || _isLikelyFishName(text)) &&
                score > 0.6) {
              allResults.add({
                'name': _formatFishName(label['description']),
                'confidence': score,
                'source': 'label_detection',
              });
            }
          }
        }

        // Check web detection
        if (responseData['responses'][0]['webDetection'] != null &&
            responseData['responses'][0]['webDetection']['webEntities'] !=
                null) {
          final webEntities =
              responseData['responses'][0]['webDetection']['webEntities']
                  as List<dynamic>;

          for (var entity in webEntities) {
            if (entity['description'] != null && entity['score'] != null) {
              final description = entity['description']
                  .toString()
                  .toLowerCase();
              final score = entity['score'] as double;

              if (_isLikelyFishName(description) && score > 0.6) {
                allResults.add({
                  'name': _formatFishName(entity['description']),
                  'confidence': score,
                  'source': 'web_detection',
                });
              }
            }
          }
        }

        // Remove duplicates and sort by confidence
        final uniqueResults = allResults
            .fold<Map<String, Map<String, dynamic>>>({}, (map, result) {
              final name = result['name'];
              if (!map.containsKey(name) ||
                  map[name]!['confidence'] < result['confidence']) {
                map[name] = result;
              }
              return map;
            })
            .values
            .toList();

        uniqueResults.sort(
          (a, b) =>
              (b['confidence'] as double).compareTo(a['confidence'] as double),
        );

        return uniqueResults;
      }

      return [];
    } catch (e) {
      if (kDebugMode) {
        print('Google Vision API Error: $e');
      }
      return [];
    }
  }

  bool _isLikelyFishName(String text) {
    // Common fish name patterns
    final fishPatterns = [
      "Baikal oilfish",
      "Bala shark",
      "Ballan wrasse",
      "Bamboo shark",
      "Banded killifish",
      "Bandfish",
      "Bangus",
      "Banjo",
      "Banjo catfish",
      "Barb",
      "Barbel",
      "Barbeled dragonfish",
      "Barbeled houndshark",
      "Barbel-less catfish",
      "Barfish",
      "Barracuda",
      "Barracudina",
      "Barramundi",
      "Barred danio",
      "Barreleye",
      "Basking shark",
      "Bass",
      "Basslet",
      "Bat ray",
      "Batfish",
      "Beachsalmon",
      "Beaked salmon",
      "Beaked sandfish",
      "Beardfish",
      "Beluga sturgeon",
      "Bengal danio",
      "Betta",
      "Bichir",
      "Bicolor goat fish",
      "Bigeye",
      "Bigeye squaretail",
      "Bighead carp",
      "Bigmouth buffalo",
      "Bigscale",
      "Bigscale pomfret",
      "Billfish",
      "Bitterling",
      "Black angelfish",
      "Black bass",
      "Black dragonfish",
      "Black mackerel",
      "Black neon tetra",
      "Black scabbardfish",
      "Black scalyfin",
      "Black sea bass",
      "Black swallower",
      "Black tetra",
      "Black triggerfish",
      "Blackchin",
      "Blackfin tuna",
      "Blackfish",
      "Blacktip reef shark",
      "Bleak",
      "Blenny",
      "Blind goby",
      "Blind shark",
      "Blobfish",
      "Blowfish",
      "Blue catfish",
      "Blue danio",
      "Blue eye trevalla",
      "Blue shark",
      "Blue triggerfish",
      "Blue whiting",
      "Blue-redstripe danio",
      "Bluefin tuna",
      "Bluefish",
      "Bluegill",
      "Blue gourami",
      "Bluntnose knifefish",
      "Bluntnose minnow",
      "Boafish",
      "Boarfish",
      "Bobtail snipe eel",
      "Bocaccio",
      "Boga",
      "Bombay duck",
      "Bonefish",
      "Bonito",
      "Bonnethead shark",
      "Bonnetmouth",
      "Bonytail",
      "Bonytongue",
      "Bowfin",
      "Boxfish",
      "Bramble shark",
      "Bream",
      "Brill",
      "Bristlemouth",
      "Bristlenose catfish",
      "Broadband dogfish",
      "Bronze corydoras",
      "Brook lamprey",
      "Brook stickleback",
      "Brook trout",
      "Brotula",
      "Brown trout",
      "Buffalo fish",
      "Bull shark",
      "Bull trout",
      "Bullhead",
      "Bullhead shark",
      "Bumblebee goby",
      "Burbot",
      "Buri",
      "Burma danio",
      "Burrowing goby",
      "Butterfish",
      "Butterfly ray",
      "Butterflyfish",
      "California flyingfish",
      "California halibut",
      "Canary rockfish",
      "Candiru",
      "Candlefish",
      "Capelin",
      "Cardinal tetra",
      "Cardinalfish",
      "Carp",
      "Carpetshark",
      "Carpsucker",
      "Cat shark",
      "Catalufa",
      "Catfish",
      "Catla",
      "Cavefish",
      "Celebes rainbowfish",
      "Central mudminnow",
      "Chain pickerel",
      "Channel bass",
      "Channel catfish",
      "Char",
      "Cherry salmon",
      "Chimaera",
      "Chinook salmon",
      "Cherubfish",
      "Chub",
      "Chubsucker",
      "Chum salmon",
      "Cichlid",
      "Cisco",
      "Climbing catfish",
      "Climbing gourami",
      "Climbing perch",
      "Clingfish",
      "Clown loach",
      "Clown triggerfish",
      "Clownfish",
      "Cobbler",
      "Cobia",
      "Cod",
      "Codlet",
      "Codling",
      "Coelacanth",
      "Coffinfish",
      "Coho salmon",
      "Coley",
      "Collared carpetshark",
      "Collared dogfish",
      "Colorado squawfish",
      "Combfish",
      "Combtail gourami",
      "Combtooth blenny",
      "Common carp",
      "Common tunny",
      "Conger eel",
      "Convict blenny",
      "Convict cichlid",
      "Cookiecutter shark",
      "Coolie loach",
      "Cornetfish",
      "Cow shark",
      "Cowfish",
      "Cownose ray",
      "Crappie",
      "Creek chub",
      "Crestfish",
      "Crevice kelpfish",
      "Croaker",
      "Crocodile icefish",
      "Crocodile shark",
      "Crucian carp",
      "Cuckoo wrasse",
      "Cusk",
      "Cusk-eel",
      "Cutlassfish",
      "Cutthroat eel",
      "Cutthroat trout",
      "Dab",
      "Dace",
      "Daggertooth pike conger",
      "Damselfish",
      "Danio",
      "Dartfish",
      "Dealfish",
      "Death Valley pupfish",
      "Deep-sea eel",
      "Deep-sea smelt",
      "Deepwater cardinalfish",
      "Deepwater flathead",
      "Deepwater stingray",
      "Delta smelt",
      "Demoiselle",
      "Denticle herring",
      "Desert pupfish",
      "Devario",
      "Devil ray",
      "Dhufish",
      "Discus",
      "Dogfish",
      "Dogfish shark",
      "Dogteeth tetra",
      "Dojo loach",
      "Dolly Varden trout",
      "Dolphin fish",
      "Dorab wolf-herring",
      "Dorado",
      "Dory",
      "Dottyback",
      "Dragon goby",
      "Dragonet",
      "Dragonfish",
      "Driftfish",
      "Driftwood catfish",
      "Drum",
      "Duckbill",
      "Duckbill eel",
      "Dusky grouper",
      "Dusky shark",
      "Dwarf gourami",
      "Dwarf loach",
      "Eagle ray",
      "Earthworm eel",
      "Eel",
      "Eel cod",
      "Eel-goby",
      "Eelpout",
      "Eeltail catfish",
      "Elasmobranch",
      "Electric catfish",
      "Electric eel",
      "Electric knifefish",
      "Electric ray",
      "Elephant fish",
      "Elephantnose fish",
      "Elver",
      "Ember parrotfish",
      "Emerald catfish",
      "Emperor",
      "Emperor angelfish",
      "Emperor bream",
      "Escolar",
      "Eucla cod",
      "Eulachon",
      "European chub",
      "European eel",
      "European flounder",
      "European minnow",
      "European perch",
      "False brotula",
      "False cat shark",
      "False moray",
      "False trevally",
      "Fangtooth",
      "Fathead sculpin",
      "Featherback",
      "Fierasfer",
      "Filefish",
      "Finback cat shark",
      "Fingerfish",
      "Fire bar danio",
      "Fire goby",
      "Firefish",
      "Flabby whale fish",
      "Flagblenny",
      "Flagfin",
      "Flagfish",
      "Flagtail",
      "Flashlight fish",
      "Flatfish",
      "Flathead",
      "Flathead catfish",
      "Flier",
      "Flounder",
      "Flying fish",
      "Flying gurnard",
      "Footballfish",
      "Forehead brooder",
      "Four-eyed fish",
      "French angelfish",
      "Freshwater eel",
      "Freshwater hatchetfish",
      "Freshwater shark",
      "Frigate mackerel",
      "Frilled shark",
      "Frogfish",
      "Frogmouth catfish",
      "Fusilier fish",
      "Galjoen fish",
      "Galtfish",
      "Gambusia",
      "Garfish",
      "Garpike",
      "Gavial",
      "Giant danio",
      "Giant gourami",
      "Giant sea bass",
      "Giant snakehead",
      "Gilt-head bream",
      "Glass catfish",
      "Glassfish",
      "Glowlight danio",
      "Glowlight tetra",
      "Goby",
      "Golden loach",
      "Golden shiner",
      "Goldeye",
      "Goldfish",
      "Goosefish",
      "Gopher rockfish",
      "Gourami",
      "Grammistes blenny",
      "Grayling",
      "Green swordtail",
      "Greenling",
      "Grenadier",
      "Grinner",
      "Grunion",
      "Gudgeon",
      "Guitarfish",
      "Gulper",
      "Gulper eel",
      "Gunnel",
      "Guppy",
      "Haddock",
      "Hake",
      "Halfbeak",
      "Halibut",
      "Halosaur",
      "Hammerhead shark",
      "Hamlet",
      "Hapuku",
      "Hardhead catfish",
      "Hatchetfish",
      "Hawaiian ladyfish",
      "Hawkfish",
      "Herring",
      "Hickory shad",
      "Hillstream loach",
      "Hog sucker",
      "Hoki",
      "Horse mackerel",
      "Horsefish",
      "Houndshark",
      "Huchen",
      "Humuhumunukunukuapua‘a",
      "Hundred fathom mora",
      "Icefish",
      "Ide",
      "Indian glassfish",
      "Indian mackerel",
      "Inanga",
      "Inconnu",
      "Inshore lizardfish",
      "Jack",
      "Jack Dempsey",
      "Japanese eel",
      "Japanese seaperch",
      "Javelin fish",
      "Jawfish",
      "Jellynose fish",
      "Jewelfish",
      "Jewfish",
      "John Dory",
      "Johnny darter",
      "Kafue pike",
      "Kaluga",
      "Kelp perch",
      "Kelp rockfish",
      "Kelp greenling",
      "Killifish",
      "King mackerel",
      "King of the herrings",
      "Kingfish",
      "Kissing gourami",
      "Knifefish",
      "Knifetooth dogfish",
      "Kokanee",
      "Kokopu",
      "Koi",
      "Kuhli loach",
      "Labyrinth fish",
      "Ladyfish",
      "Lagena",
      "Lake chub",
      "Lake trout",
      "Lamprey",
      "Lancetfish",
      "Lanternfish",
      "Large-eye bream",
      "Large-eye dentex",
      "Largemouth bass",
      "Largemouth buffalo",
      "Leaffish",
      "Leatherjacket fish",
      "Lele",
      "Lemon shark",
      "Lenok",
      "Leopard danio",
      "Lightfish",
      "Limefish",
      "Ling",
      "Lingcod",
      "Lionfish",
      "Livebearer",
      "Lizardfish",
      "Loach",
      "Loach catfish",
      "Loach goby",
      "Loach minnow",
      "Long-finned char",
      "Long-finned pike",
      "Long-whiskered catfish",
      "Longhorn cowfish",
      "Longjaw mudsucker",
      "Longnose chimaera",
      "Longnose dace",
      "Longnose lancetfish",
      "Longnose sucker",
      "Longnose whiptail catfish",
      "Lookdown",
      "Loosejaw",
      "Lost River sucker",
      "Louvar",
      "Loweye catfish",
      "Luce",
      "Lumpfish",
      "Lumpsucker",
      "Lungfish",
      "Luminous hake",
      "Lurefish",
      "Lyretail",
    ];

    return fishPatterns.any((pattern) => text.contains(pattern));
  }

  String _formatFishName(String name) {
    // Capitalize properly and remove unnecessary words
    return name
        .split(' ')
        .map((word) => word[0].toUpperCase() + word.substring(1).toLowerCase())
        .join(' ')
        .replaceAll(' Fish', '')
        .replaceAll('(fish)', '')
        .replaceAll('(Fish)', '')
        .trim();
  }

  // Enhanced DeepSeek API Integration
  Future<String> _getFishDescription(String fishName) async {
    if (fishName == 'Unknown' || fishName.isEmpty) {
      return 'Could not identify the fish to get more information.';
    }

    try {
      final response = await http.post(
        Uri.parse('https://openrouter.ai/api/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_deepSeekApiKey',
          'HTTP-Referer': 'https://yourapp.com',
          'X-Title': 'Fish Identifier',
        },
        body: jsonEncode({
          'model': 'deepseek/deepseek-chat-V3-0324:free',
          'messages': [
            {
              'role': 'system',
              'content':
                  'You are a marine biologist specializing in fish species. Provide accurate, name and scientific information about fish in a clear, engaging manner. Structure your response with clear paragraphs.',
            },
            {
              'role': 'user',
              'content':
                  '''
Provide a comprehensive description of the $fishName including:

1. name and scientific classification (Family, Genus, Species if known)
2. Physical characteristics (size, color, distinctive features)
3. Habitat and geographical distribution
4. Diet and feeding habits
5. Behavior and interesting facts
6. Conservation status if relevant

Please keep it under 200 words and make it informative yet accessible.
''',
            },
          ],
          'max_tokens': 300,
          'temperature': 0.7,
        }),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData['choices'] != null &&
            responseData['choices'][0]['message'] != null) {
          return responseData['choices'][0]['message']['content'];
        } else {
          return 'No additional information available for $fishName.';
        }
      } else {
        return 'Could not retrieve additional information. Status: ${response.statusCode}';
      }
    } catch (e) {
      if (kDebugMode) {
        print('DeepSeek API Error: $e');
      }
      return 'Error retrieving information. Please check your API key and connection.';
    }
  }
}

class CameraScreen extends StatefulWidget {
  final CameraDescription camera;
  final Function(File) onImageCaptured;

  const CameraScreen({
    super.key,
    required this.camera,
    required this.onImageCaptured,
  });

  @override
  CameraScreenState createState() => CameraScreenState();
}

class CameraScreenState extends State<CameraScreen>
    with SingleTickerProviderStateMixin {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;
  late AnimationController _animationController;
  bool _isProcessing = false;
  bool _isCaptured = false;

  @override
  void initState() {
    super.initState();

    // Initialize camera controller
    _controller = CameraController(widget.camera, ResolutionPreset.high);
    _initializeControllerFuture = _controller.initialize();

    // Initialize animation controller for scanning effect
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _takePicture() async {
    try {
      setState(() {
        _isProcessing = true;
      });

      // Ensure camera is initialized
      await _initializeControllerFuture;

      // Attempt to take a picture
      final XFile picture = await _controller.takePicture();
      final imageFile = File(picture.path);

      setState(() {
        _isCaptured = true;
        _isProcessing = false;
      });

      // Show bottom sheet with captured image
      _showResultBottomSheet(imageFile);
    } catch (e) {
      if (kDebugMode) {
        print('Error taking picture: $e');
      }
      setState(() {
        _isProcessing = false;
      });
    }
  }

  void _showResultBottomSheet(File imageFile) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ResultBottomSheet(
        imageFile: imageFile,
        onConfirm: () {
          widget.onImageCaptured(imageFile);
          Navigator.pop(context); // Close bottom sheet
          Navigator.pop(context); // Return to main screen
        },
        onRetake: () {
          Navigator.pop(context); // Close bottom sheet
          setState(() {
            _isCaptured = false;
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return Stack(
              children: [
                // Camera preview
                CameraPreview(_controller),

                // Scanning overlay
                if (!_isCaptured)
                  CustomPaint(
                    painter: ScannerOverlay(animation: _animationController),
                  ),

                // Center fish message
                if (!_isCaptured)
                  const Positioned(
                    top: 50,
                    left: 0,
                    right: 0,
                    child: Text(
                      'Center the fish in the frame',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        shadows: [
                          Shadow(
                            blurRadius: 10,
                            color: Colors.black,
                            offset: Offset(2, 2),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Close button
                if (!_isCaptured)
                  Positioned(
                    top: 40,
                    left: 20,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),

                // Capture button (floating action button style)
                if (!_isCaptured)
                  Positioned(
                    bottom: 40,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GestureDetector(
                        onTap: _takePicture,
                        child: Container(
                          width: 70,
                          height: 70,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                            color: Colors.transparent,
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Processing indicator
                if (_isProcessing)
                  const Positioned.fill(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                          SizedBox(height: 20),
                          Text(
                            'Capturing image...',
                            style: TextStyle(color: Colors.white, fontSize: 18),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          } else {
            return const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            );
          }
        },
      ),
    );
  }
}

class ScannerOverlay extends CustomPainter {
  final Animation<double> animation;

  ScannerOverlay({required this.animation}) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    // Draw a semi-transparent overlay with a clear viewfinder in the center
    final paint = Paint()..color = Colors.black.withOpacity(0.4);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);

    // Clear the center area (viewfinder)
    final centerWidth = size.width * 0.7;
    final centerHeight = size.height * 0.5;
    final centerX = (size.width - centerWidth) / 2;
    final centerY = (size.height - centerHeight) / 2;

    final clearPaint = Paint()..blendMode = BlendMode.clear;
    canvas.drawRect(
      Rect.fromLTWH(centerX, centerY, centerWidth, centerHeight),
      clearPaint,
    );

    // Draw viewfinder border
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawRect(
      Rect.fromLTWH(centerX, centerY, centerWidth, centerHeight),
      borderPaint,
    );

    // Draw corner marks
    final cornerLength = 20.0;
    final cornerPaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 4.0;

    // Top left
    canvas.drawLine(
      Offset(centerX, centerY),
      Offset(centerX + cornerLength, centerY),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(centerX, centerY),
      Offset(centerX, centerY + cornerLength),
      cornerPaint,
    );

    // Top right
    canvas.drawLine(
      Offset(centerX + centerWidth, centerY),
      Offset(centerX + centerWidth - cornerLength, centerY),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(centerX + centerWidth, centerY),
      Offset(centerX + centerWidth, centerY + cornerLength),
      cornerPaint,
    );

    // Bottom left
    canvas.drawLine(
      Offset(centerX, centerY + centerHeight),
      Offset(centerX + cornerLength, centerY + centerHeight),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(centerX, centerY + centerHeight),
      Offset(centerX, centerY + centerHeight - cornerLength),
      cornerPaint,
    );

    // Bottom right
    canvas.drawLine(
      Offset(centerX + centerWidth, centerY + centerHeight),
      Offset(centerX + centerWidth - cornerLength, centerY + centerHeight),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(centerX + centerWidth, centerY + centerHeight),
      Offset(centerX + centerWidth, centerY + centerHeight - cornerLength),
      cornerPaint,
    );

    // Draw the animated scanning line
    final scanLinePaint = Paint()
      ..color = Colors.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    final lineY = centerY + (centerHeight * animation.value);
    canvas.drawLine(
      Offset(centerX, lineY),
      Offset(centerX + centerWidth, lineY),
      scanLinePaint,
    );
  }

  @override
  bool shouldRepaint(ScannerOverlay oldDelegate) => true;
}

class ResultBottomSheet extends StatelessWidget {
  final File imageFile;
  final VoidCallback onConfirm;
  final VoidCallback onRetake;

  const ResultBottomSheet({
    super.key,
    required this.imageFile,
    required this.onConfirm,
    required this.onRetake,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 40,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey[400],
              borderRadius: BorderRadius.circular(10),
            ),
          ),

          // Captured image preview
          Container(
            height: 120,
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(imageFile, fit: BoxFit.cover),
            ),
          ),

          const SizedBox(height: 20),

          // Title
          const Text(
            'Fish Captured!',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 10),

          // Description
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'The image has been captured successfully. Confirm to identify the fish or retake if needed.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ),

          const Spacer(),

          // Buttons
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                // Retake button
                Expanded(
                  child: OutlinedButton(
                    onPressed: onRetake,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(color: Colors.blue[700]!),
                    ),
                    child: Text(
                      'Retake',
                      style: TextStyle(color: Colors.blue[700], fontSize: 16),
                    ),
                  ),
                ),

                const SizedBox(width: 16),

                // Confirm button
                Expanded(
                  child: ElevatedButton(
                    onPressed: onConfirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[700],
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text(
                      'Identify Fish',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
