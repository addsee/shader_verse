import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'galaxy_shader_painter.dart';

class MoonData {
  final String name;
  final double orbitRadius;
  final double speed;
  final double size;
  MoonData({
    required this.name,
    required this.orbitRadius,
    required this.speed,
    required this.size,
  });
}

class PlanetData {
  final int id;
  final String name;
  final double orbitRadius;
  final double speed;
  final double size;
  final Color color;
  final String description;
  final Map<String, String> stats;
  final List<MoonData> moons;

  PlanetData({
    required this.id,
    required this.name,
    required this.orbitRadius,
    required this.speed,
    required this.size,
    required this.color,
    required this.description,
    required this.stats,
    required this.moons,
  });
}

class GalaxyScreen extends StatefulWidget {
  const GalaxyScreen({super.key});

  @override
  State<GalaxyScreen> createState() => _GalaxyScreenState();
}

class _GalaxyScreenState extends State<GalaxyScreen>
    with TickerProviderStateMixin {
  FragmentProgram? _program;
  late Ticker _ticker;

  // Shader State
  double _time = 0.0;
  double _zoom = 1.0;
  Offset _offset = Offset.zero;

  // Control State
  double _coronaIntensity = 0.8;
  double _starBrightness = 1.0;
  double _lensingStrength = 0.5;
  double _auroraIntensity = 0.6;
  bool _showToolbox = false;

  // Focus Mode State
  PlanetData? _selectedPlanet;
  late AnimationController _focusController;

  final List<PlanetData> _planets = [
    PlanetData(
      id: 1,
      name: "MERCURY",
      orbitRadius: 0.25,
      speed: 4.1,
      size: 0.012,
      color: const Color(0xFF9E9E9E),
      description: "Closest to the Sun.",
      stats: {"MASS": "0.33e24 kg", "GRAVITY": "3.7m/s²"},
      moons: [],
    ),
    PlanetData(
      id: 2,
      name: "VENUS",
      orbitRadius: 0.35,
      speed: 1.6,
      size: 0.022,
      color: const Color(0xFFFFCC80),
      description: "Earth's twin.",
      stats: {"MASS": "4.87e24 kg", "GRAVITY": "8.9m/s²"},
      moons: [],
    ),
    PlanetData(
      id: 3,
      name: "EARTH",
      orbitRadius: 0.50,
      speed: 1.0,
      size: 0.028,
      color: const Color(0xFF2196F3),
      description: "Our home.",
      stats: {"MASS": "5.97e24 kg", "GRAVITY": "9.8m/s²"},
      moons: [
        MoonData(name: "MOON", orbitRadius: 0.06, speed: 12.0, size: 0.006),
      ],
    ),
    PlanetData(
      id: 4,
      name: "MARS",
      orbitRadius: 0.65,
      speed: 0.53,
      size: 0.020,
      color: const Color(0xFFFF5252),
      description: "The Red Planet.",
      stats: {"MASS": "0.64e24 kg", "GRAVITY": "3.7m/s²"},
      moons: [],
    ),
    PlanetData(
      id: 5,
      name: "JUPITER",
      orbitRadius: 0.90,
      speed: 0.15,
      size: 0.075,
      color: const Color(0xFFD7CCC8),
      description: "Gas Giant.",
      stats: {"MASS": "1898e24 kg", "GRAVITY": "24.8m/s²"},
      moons: [],
    ),
    PlanetData(
      id: 6,
      name: "SATURN",
      orbitRadius: 1.25,
      speed: 0.08,
      size: 0.065,
      color: const Color(0xFFFFF59D),
      description: "Ringed Planet.",
      stats: {"MASS": "568e24 kg", "GRAVITY": "10.4m/s²"},
      moons: [],
    ),
    PlanetData(
      id: 7,
      name: "URANUS",
      orbitRadius: 1.60,
      speed: 0.04,
      size: 0.035,
      color: const Color(0xFFB2EBF2),
      description: "Ice Giant.",
      stats: {"MASS": "86.8e24 kg", "GRAVITY": "8.7m/s²"},
      moons: [],
    ),
    PlanetData(
      id: 8,
      name: "NEPTUNE",
      orbitRadius: 1.90,
      speed: 0.02,
      size: 0.033,
      color: const Color(0xFF3F51B5),
      description: "Windiest Planet.",
      stats: {"MASS": "102e24 kg", "GRAVITY": "11.1m/s²"},
      moons: [],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadShader();
    _ticker = createTicker((elapsed) {
      if (_program != null) setState(() => _time += 0.016);
    });
    _ticker.start();
    _focusController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  Future<void> _loadShader() async {
    try {
      final program = await FragmentProgram.fromAsset('shaders/galaxy.frag');
      setState(() => _program = program);
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  void _onTapDown(TapDownDetails details, Size size) {
    if (_selectedPlanet != null || _showToolbox) return;
    final RenderBox box = context.findRenderObject() as RenderBox;
    final Offset localPos = box.globalToLocal(details.globalPosition);
    final double aspect = size.width / size.height;

    // Convert tap to normalized UV matching the shader
    final Offset tapUV =
        (Offset(
              (localPos.dx / size.width - 0.5) * aspect,
              (localPos.dy / size.height - 0.5),
            ) /
            _zoom) -
        _offset;

    final double t = _time * 0.4;
    PlanetData? hitPlanet;

    for (var p in _planets) {
      final double px = math.cos(t * p.speed) * p.orbitRadius;
      final double pz = math.sin(t * p.speed) * p.orbitRadius;
      final double py = pz * 0.4; // camTilt = 0.4

      // Calculate visual scale based on depth (matching shader)
      final double depth = pz + 5.0; // camDist = 5.0
      final double visualScale = 3.0 / depth;
      final double visualRadius = p.size * visualScale;

      final double dx = tapUV.dx - px;
      final double dy = tapUV.dy - py;

      // Use a generous hit radius for better mobile experience
      final double hitRadius = math.max(0.04, visualRadius * 4.0);

      if (math.sqrt(dx * dx + dy * dy) < hitRadius) {
        hitPlanet = p;
        break;
      }
    }

    if (hitPlanet != null) {
      setState(() => _selectedPlanet = hitPlanet);
      _focusController.forward();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_program != null)
            GestureDetector(
              onTapDown: (details) => _onTapDown(details, size),
              child: AnimatedBuilder(
                animation: _focusController,
                builder: (context, child) {
                  return CustomPaint(
                    painter: GalaxyShaderPainter(
                      shader: _program!.fragmentShader(),
                      time: _time,
                      offset: _offset,
                      zoom: _zoom,
                      focusFactor: _focusController.value,
                      selectedPlanetPos: _selectedPlanet != null
                          ? Offset(
                              _selectedPlanet!.orbitRadius,
                              _selectedPlanet!.speed,
                            )
                          : Offset.zero,
                      selectedPlanetId: _selectedPlanet?.id.toDouble() ?? 0.0,
                      selectedPlanetColor:
                          _selectedPlanet?.color ?? Colors.white,
                      coronaIntensity: _coronaIntensity,
                      starBrightness: _starBrightness,
                      lensingStrength: _lensingStrength,
                      auroraIntensity: _auroraIntensity,
                    ),
                  );
                },
              ),
            )
          else
            const Center(
              child: CircularProgressIndicator(color: Colors.white12),
            ),

          if (_selectedPlanet == null) _buildMainHUD() else _buildFocusHUD(),

          if (!_showToolbox && _selectedPlanet == null)
            Positioned(
              bottom: 40,
              right: 40,
              child: FloatingActionButton(
                backgroundColor: Colors.white.withValues(alpha: 0.1),
                onPressed: () => setState(() => _showToolbox = true),
                child: const Icon(Icons.tune, color: Colors.blueAccent),
              ),
            ),

          if (_showToolbox) _buildToolbox(),
        ],
      ),
    );
  }

  Widget _buildToolbox() {
    return Positioned(
      bottom: 40,
      right: 40,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "SHADER TOOLBOX",
                      style: TextStyle(
                        color: Colors.blueAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white54,
                        size: 16,
                      ),
                      onPressed: () => setState(() => _showToolbox = false),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildSlider(
                  "SUN FIRE",
                  _coronaIntensity,
                  (v) => setState(() => _coronaIntensity = v),
                ),
                _buildSlider(
                  "STARS",
                  _starBrightness,
                  (v) => setState(() => _starBrightness = v),
                ),
                _buildSlider(
                  "LENSING",
                  _lensingStrength,
                  (v) => setState(() => _lensingStrength = v),
                ),
                _buildSlider(
                  "AURORA",
                  _auroraIntensity,
                  (v) => setState(() => _auroraIntensity = v),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlider(String label, double value, Function(double) onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 8)),
        Slider(
          value: value,
          min: 0.0,
          max: 2.0,
          activeColor: Colors.blueAccent,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildMainHUD() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "SHADERVERSE",
              style: TextStyle(
                color: Colors.white,
                fontSize: 40,
                fontWeight: FontWeight.w900,
                letterSpacing: 16,
              ),
            ),
            const Spacer(),
            const Text(
              "TAP PLANET TO EXPLORE • TUNE SHADER IN TOOLBOX",
              style: TextStyle(
                color: Colors.blueAccent,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFocusHUD() {
    return AnimatedBuilder(
      animation: _focusController,
      builder: (context, child) {
        return Opacity(
          opacity: _focusController.value,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(40.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios,
                      color: Colors.white,
                      size: 24,
                    ),
                    onPressed: () => _focusController.reverse().then(
                      (_) => setState(() => _selectedPlanet = null),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _selectedPlanet?.name ?? "",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 64,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: 400,
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedPlanet?.description ?? "",
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Wrap(
                          spacing: 40,
                          children:
                              _selectedPlanet?.stats.entries
                                  .map(
                                    (e) => Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          e.key,
                                          style: const TextStyle(
                                            color: Colors.blueAccent,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          e.value,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                  .toList() ??
                              [],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
