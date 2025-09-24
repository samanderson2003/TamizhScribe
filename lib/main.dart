import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Whisper Tamil Test',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const WhisperTestPage(),
    );
  }
}

class WhisperTestPage extends StatefulWidget {
  const WhisperTestPage({super.key});

  @override
  State<WhisperTestPage> createState() => _WhisperTestPageState();
}

class _WhisperTestPageState extends State<WhisperTestPage> {
  // =======================================================================
  // API KEY IS NOW SECURELY LOADED FROM ENVIRONMENT VARIABLES (.env file)
  // =======================================================================
  String get _apiKey => dotenv.env['OPENAI_API_KEY'] ?? '';
  // =======================================================================

  // State variables
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  bool _isTranscribing = false;
  String _statusText = "Press the mic to start singing";
  String _transcribedText = "";

  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await Permission.microphone.request();
  }

  @override
  void dispose() {
    _audioRecorder.dispose();
    super.dispose();
  }

  /// Toggles the recording state.
  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  /// Starts the audio recording.
  Future<void> _startRecording() async {
    if (await _audioRecorder.hasPermission()) {
      final appDocumentsDir = await getApplicationDocumentsDirectory();
      final filePath = '${appDocumentsDir.path}/recording.m4a';

      await _audioRecorder.start(const RecordConfig(), path: filePath);

      setState(() {
        _isRecording = true;
        _statusText = "Recording... Press mic to stop";
        _transcribedText = "";
      });
    } else {
      setState(() {
        _statusText = "Microphone permission is required.";
      });
    }
  }

  /// Stops the audio recording and starts transcription.
  Future<void> _stopRecording() async {
    final filePath = await _audioRecorder.stop();
    setState(() {
      _isRecording = false;
      _isTranscribing = true;
      _statusText = "Recording stopped. Transcribing...";
    });

    if (filePath != null) {
      await _transcribeAudio(filePath);
    }

    setState(() {
      _isTranscribing = false;
      _statusText = "Press the mic to start singing again";
    });
  }

  /// Sends the audio file to the Whisper API for transcription.
  Future<void> _transcribeAudio(String filePath) async {
    if (_apiKey.isEmpty) {
      setState(() {
        _transcribedText =
            "ERROR: Please add your OpenAI API Key to the .env file.";
      });
      return;
    }

    final url = Uri.parse('https://api.openai.com/v1/audio/transcriptions');
    final request = http.MultipartRequest('POST', url);

    request.headers['Authorization'] = 'Bearer $_apiKey';
    request.fields['model'] = 'whisper-1';
    // This is the crucial part: we specify the language as Tamil.
    request.fields['language'] = 'ta';
    request.files.add(await http.MultipartFile.fromPath('file', filePath));

    try {
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        setState(() {
          _transcribedText = decoded['text'];
        });
      } else {
        final error = json.decode(response.body);
        setState(() {
          _transcribedText = "Error: ${error['error']['message']}";
        });
      }
    } catch (e) {
      setState(() {
        _transcribedText =
            "Error: Failed to connect to the API. ${e.toString()}";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Whisper Tamil Singing Test'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                _statusText,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              // The main recording button
              IconButton(
                icon: Icon(_isRecording ? Icons.stop_circle : Icons.mic),
                iconSize: 80,
                color: _isRecording
                    ? Colors.red
                    : Theme.of(context).primaryColor,
                onPressed: _toggleRecording,
              ),
              const SizedBox(height: 30),

              if (_isTranscribing)
                const CircularProgressIndicator()
              else if (_transcribedText.isNotEmpty)
                Expanded(
                  child: SingleChildScrollView(
                    child: Container(
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Transcription Result:',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _transcribedText,
                            style: Theme.of(
                              context,
                            ).textTheme.bodyLarge?.copyWith(fontSize: 20),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
