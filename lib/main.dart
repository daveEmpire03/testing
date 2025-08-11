// Flutter Music App — single-file example (lib/main.dart)
// Pubspec dependencies (add to pubspec.yaml under dependencies):
//   just_audio: ^0.9.34
//   rxdart: ^0.27.6
//   provider: ^6.0.5
// Add Android internet permission if using network audio:
//   <uses-permission android:name="android.permission.INTERNET" />

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import 'package:provider/provider.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AudioPlayerManager()..init(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Flutter Music App',
        theme: ThemeData(primarySwatch: Colors.indigo, useMaterial3: true),
        home: const HomePage(),
      ),
    );
  }
}

// Simple model for a track
class Track {
  final String id;
  final String title;
  final String artist;
  final String url;
  final String artwork; // network image url or asset path

  Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.url,
    required this.artwork,
  });
}

// Sample tracks (royalty-free samples)
final List<Track> sampleTracks = [
  Track(
    id: '1',
    title: 'Acoustic Breeze',
    artist: 'Bensound',
    url: 'https://www.bensound.com/bensound-music/bensound-acousticbreeze.mp3',
    artwork: 'https://www.bensound.com/bspace_img/6.jpg',
  ),
  Track(
    id: '2',
    title: 'Sunny',
    artist: 'Bensound',
    url: 'https://www.bensound.com/bensound-music/bensound-sunny.mp3',
    artwork: 'https://www.bensound.com/bspace_img/5.jpg',
  ),
  Track(
    id: '3',
    title: 'Slow Motion',
    artist: 'Bensound',
    url:
        'https://open.spotify.com/track/5GyaXqMfcIGHfmTUITFacS?si=70347de9b2894b4a',
    artwork: 'https://www.bensound.com/bspace_img/9.jpg',
  ),
];

class AudioPlayerManager extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();

  List<Track> playlist = sampleTracks;
  int currentIndex = 0;

  bool get playing => _player.playing;
  Track get currentTrack => playlist[currentIndex];
  AudioPlayer get player => _player;

  Future<void> init() async {
    try {
      await _player.setAudioSource(
        ConcatenatingAudioSource(
          children: playlist
              .map((t) => AudioSource.uri(Uri.parse(t.url), tag: t))
              .toList(),
        ),
      );

      _player.currentIndexStream.listen((idx) {
        if (idx != null && idx >= 0) {
          currentIndex = idx;
          notifyListeners();
        }
      });

      _player.playerStateStream.listen((state) {
        notifyListeners();
      });
    } catch (e) {
      debugPrint('Error initializing audio player: $e');
    }
  }

  Future<void> playTrackAt(int index) async {
    if (index < 0 || index >= playlist.length) return;
    await _player.seek(Duration.zero, index: index);
    await _player.play();
  }

  Future<void> play() => _player.play();
  Future<void> pause() => _player.pause();
  Future<void> stop() => _player.stop();

  Future<void> seek(Duration position) => _player.seek(position);

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }
}

// Helper class combining position streams for UI
class PositionData {
  final Duration position;
  final Duration bufferedPosition;
  final Duration? duration;

  PositionData(this.position, this.bufferedPosition, this.duration);
}

Stream<PositionData> getPositionDataStream(AudioPlayer player) {
  return Rx.combineLatest3<Duration, Duration, Duration?, PositionData>(
    player.positionStream,
    player.bufferedPositionStream,
    player.durationStream,
    (position, bufferedPosition, duration) =>
        PositionData(position, bufferedPosition, duration),
  );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final manager = Provider.of<AudioPlayerManager>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Music App'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.black12,
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4A148C), Color(0xFF0D47A1)],
          ),
        ),
        padding: const EdgeInsets.only(top: kToolbarHeight + 20),
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
                itemCount: manager.playlist.length,
                itemBuilder: (context, index) {
                  final track = manager.playlist[index];
                  final isCurrent = index == manager.currentIndex;
                  return Card(
                    color: Colors.white10,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(8),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          track.artwork,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 56,
                            height: 56,
                            color: Colors.grey[300],
                            child: const Icon(Icons.music_note),
                          ),
                        ),
                      ),
                      title: Text(
                        track.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        track.artist,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      trailing: isCurrent && manager.playing
                          ? const Icon(Icons.equalizer, color: Colors.white)
                          : null,
                      onTap: () => manager.playTrackAt(index),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1, color: Colors.white24),
            // Player controls
            PlayerPanel(),
          ],
        ),
      ),
    );
  }
}

class PlayerPanel extends StatelessWidget {
  PlayerPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final manager = Provider.of<AudioPlayerManager>(context);
    final player = manager.player;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.35),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  manager.currentTrack.artwork,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 64,
                    height: 64,
                    color: Colors.grey[300],
                    child: const Icon(Icons.music_note),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      manager.currentTrack.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      manager.currentTrack.artist,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                iconSize: 40,
                color: Colors.white,
                onPressed: () {
                  if (manager.playing) {
                    manager.pause();
                  } else {
                    manager.play();
                  }
                },
                icon: Icon(
                  manager.playing
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_fill,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          StreamBuilder<PositionData>(
            stream: getPositionDataStream(player),
            builder: (context, snapshot) {
              final positionData = snapshot.data;
              final position = positionData?.position ?? Duration.zero;
              final duration =
                  positionData?.duration ?? player.duration ?? Duration.zero;

              return Column(
                children: [
                  Slider(
                    min: 0.0,
                    max: duration.inMilliseconds.toDouble().clamp(
                      1.0,
                      double.infinity,
                    ),
                    value: position.inMilliseconds.toDouble().clamp(
                      0.0,
                      duration.inMilliseconds.toDouble().clamp(
                        1.0,
                        double.infinity,
                      ),
                    ),
                    onChanged: (value) {
                      manager.seek(Duration(milliseconds: value.round()));
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _formatDuration(position),
                          style: const TextStyle(color: Colors.white70),
                        ),
                        Text(
                          _formatDuration(duration),
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: const Icon(Icons.skip_previous, color: Colors.white),
                onPressed: () {
                  final idx =
                      (manager.currentIndex - 1 + manager.playlist.length) %
                      manager.playlist.length;
                  manager.playTrackAt(idx);
                },
              ),
              IconButton(
                iconSize: 48,
                color: Colors.white,
                icon: Icon(
                  manager.playing ? Icons.pause_circle : Icons.play_circle,
                ),
                onPressed: () {
                  if (manager.playing) {
                    manager.pause();
                  } else {
                    manager.play();
                  }
                },
              ),
              IconButton(
                icon: const Icon(Icons.skip_next, color: Colors.white),
                onPressed: () {
                  final idx =
                      (manager.currentIndex + 1) % manager.playlist.length;
                  manager.playTrackAt(idx);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
