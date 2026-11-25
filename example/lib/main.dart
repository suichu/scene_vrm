import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scene_vrm/scene_vrm.dart';
import 'package:vector_math/vector_math.dart' as vm32;
import 'package:flutter/services.dart' show rootBundle;
import 'package:vector_math/vector_math_64.dart' hide Colors;

import 'orbit.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VRM Example',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
      home: const MyHomePage(title: 'VRM Example'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  Uint8List? _blob;

  @override
  void initState() {
    super.initState();
    rootBundle.load("assets/mendako_chan.vrm").then((asset) {
      final blob = asset.buffer.asUint8List();
      setState(() {
        _blob = blob;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final blob = _blob;
    return Scaffold(
      body: Stack(
        children: [
          if (blob != null) _Viewer(blob: blob),
          Positioned(
            left: 16,
            bottom: 16,
            child: FloatingActionButton(
              mini: true,
              child: Icon(Icons.file_open),
              onPressed: () {
                FilePicker.pickFile().then((file) {
                  if (file != null) {
                    file
                        .readAsBytes()
                        .then((bytes) {
                          setState(() {
                            _blob = bytes;
                          });
                        })
                        .catchError((error) {
                          debugPrint(error.toString());
                        });
                  }
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Viewer extends StatefulWidget {
  final Uint8List blob;

  _Viewer({required this.blob}) : super(key: ObjectKey(blob));

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> with SingleTickerProviderStateMixin {
  final Scene scene = Scene();
  final OrbitController orbit = OrbitController(
    lookFrom: Vector3(0.0, 0.5, -1.5),
    lookAt: Vector3(0.0, 0.5, 0.0),
  );
  bool _initialized = false;
  late Ticker _ticker;

  @override
  void initState() {
    super.initState();

    _ticker = createTicker((_) {
      setState(() {});
    });

    loadVrmBytes(widget.blob)
        .then((avatar) async {
          final humanoid = avatar.getComponent<Vrm>();
          if (humanoid != null) {
            final headY = humanoid.skeleton.head.node.globalTransform
                .getTranslation()
                .y;
            final hipsY = humanoid.skeleton.hips.node.globalTransform
                .getTranslation()
                .y;

            orbit.reset(
              lookFrom: Vector3(0, hipsY, (headY - hipsY) * -5),
              lookAt: Vector3(0, hipsY, 0),
            );

            final animation = await VrmAnimation.fromAsset(
              "assets/VRMA_01.vrma",
            );
            final clip = humanoid.createAnimationClip(animation);
            clip.play();
          }

          _ticker.start();

          final bytes = await rootBundle.load("assets/lightroom_14b.hdr");
          final env = await EnvironmentMap.fromEquirectImageBytes(
            bytes: bytes.buffer.asUint8List(),
          );

          scene.add(avatar);
          scene.directionalLight = DirectionalLight(
            direction: vm32.Vector3(1, -1.0, 0), // the way the light travels
            castsShadow: true,
            intensity: 1,
          );

          scene.environment = env;

          setState(() {
            _initialized = true;
          });
        })
        .catchError((error) {
          debugPrint(error.toString());
        });
  }

  @override
  void dispose() {
    _ticker.dispose();
    orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) return SizedBox.expand();

    return SizedBox.expand(
      child: OrbitGestureDetector(
        controller: orbit,
        child: SceneView(
          scene,
          cameraBuilder: (_) {
            final from = orbit.transform.getTranslation();
            final to = orbit.lookAt;
            final up = orbit.transform.up;

            return PerspectiveCamera(
              fovRadiansY: orbit.fov * degrees2Radians,
              position: vm32.Vector3(from.x, from.y, from.z),
              target: vm32.Vector3(to.x, to.y, to.z),
              up: vm32.Vector3(up.x, up.y, up.z),
            );
          },
        ),
      ),
    );
  }
}
