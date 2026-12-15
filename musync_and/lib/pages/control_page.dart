import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:musync_and/widgets/control_swap_widgets.dart';
import 'package:musync_and/widgets/control_widgets.dart';
import 'package:musync_and/widgets/sound_control.dart';

class ControlPage extends StatefulWidget {
  const ControlPage({super.key});

  @override
  State<ControlPage> createState() => _ControlPageState();
}

class _ControlPageState extends State<ControlPage> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    super.dispose();
  }

  Widget _buildPortraitLayout() {
    return Column(
      children: [
        buildTrackInfoPanel(height: 130),
        const SizedBox(height: 10),
        buildPlayerButtons(),
        const SizedBox(height: 10),
        Expanded(child: buildShuffleRepeatButtons()),
        const SizedBox(height: 10),
        const SoundControl(),
        const SizedBox(height: 10),
        Expanded(child: buildPlaylistStatusPanel()),
        const SizedBox(height: 10),
        const ControlSwapWidgets(),
      ],
    );
  }

  Widget _buildLandscapeLayout() {
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: Column(
            children: [
              buildTrackInfoPanel(height: 120),
              const SizedBox(height: 8),
              Expanded(child: buildPlayerButtons(fillHeight: true)),
              const SizedBox(height: 8),
              const SoundControl(height: 48),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 5,
          child: Column(
            children: [
              Expanded(flex: 4, child: buildPlaylistStatusPanel()),
              const SizedBox(height: 8),
              Expanded(flex: 2, child: buildShuffleRepeatButtons()),
              const SizedBox(height: 8),
              const ControlSwapWidgets(),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top,
          bottom: MediaQuery.of(context).padding.bottom + 8,
          left: 8,
          right: 8,
        ),
        color: Theme.of(context).scaffoldBackgroundColor,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isLandscape = constraints.maxWidth > constraints.maxHeight;
            return isLandscape
                ? _buildLandscapeLayout()
                : _buildPortraitLayout();
          },
        ),
      ),
    );
  }
}
