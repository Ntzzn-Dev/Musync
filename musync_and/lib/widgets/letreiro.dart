import 'package:flutter/material.dart';

class Letreiro extends StatefulWidget {
  final String texto;
  final double blankSpace;
  final int timeStoped;
  final int fullTime;
  final double? fontSize;
  final FontWeight? fontWeight;
  final Color? color;
  final Alignment alignment;

  const Letreiro({
    super.key,
    required this.texto,
    required this.blankSpace,
    required this.timeStoped,
    required this.fullTime,
    this.fontSize = 16,
    this.fontWeight = FontWeight.normal,
    this.color,
    this.alignment = Alignment.center,
  });

  @override
  State<Letreiro> createState() => _LetreiroState();
}

class _LetreiroState extends State<Letreiro> {
  late final ScrollController _scrollController;
  late GlobalKey _textKey;
  bool _isScrolling = false;
  int _scrollGeneration = 0;
  double _targetScrollOffset = 0;
  bool _centralizar = false;

  @override
  void initState() {
    super.initState();
    _textKey = GlobalKey();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureAndScroll());
  }

  @override
  void didUpdateWidget(covariant Letreiro oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.texto != widget.texto ||
        oldWidget.fontSize != widget.fontSize ||
        oldWidget.blankSpace != widget.blankSpace) {
      _stopScroll();
      _centralizar = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureAndScroll());
    }
  }

  void _measureAndScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;

      final textContext = _textKey.currentContext;
      if (textContext == null || !textContext.mounted) return;

      final textBox = textContext.findRenderObject() as RenderBox?;
      if (textBox == null || !mounted || !_scrollController.hasClients) return;

      final textWidth = textBox.size.width;
      _targetScrollOffset = textWidth + widget.blankSpace;

      final viewportWidth = _scrollController.position.viewportDimension;
      if (textWidth > viewportWidth) {
        if (_centralizar) {
          setState(() => _centralizar = false);
        }
        _startScroll();
      } else {
        _stopScroll();
        if (!_centralizar) {
          setState(() => _centralizar = true);
        }
      }
    });
  }

  void _startScroll() async {
    if (_isScrolling || !mounted || !_scrollController.hasClients) return;
    _isScrolling = true;
    final generation = _scrollGeneration;

    try {
      while (mounted &&
          generation == _scrollGeneration &&
          _scrollController.hasClients) {
        await _scrollController.animateTo(
          _targetScrollOffset,
          duration: Duration(seconds: widget.fullTime),
          curve: Curves.linear,
        );
        if (!mounted ||
            generation != _scrollGeneration ||
            !_scrollController.hasClients) {
          break;
        }
        _scrollController.jumpTo(0);
        await Future.delayed(Duration(milliseconds: widget.timeStoped));
      }
    } finally {
      if (generation == _scrollGeneration) _isScrolling = false;
    }
  }

  void _stopScroll() {
    _scrollGeneration++;
    _isScrolling = false;
    if (mounted && _scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scrollGeneration++;
    _scrollController.dispose();
    super.dispose();
  }

  double measureTextHeight(String text, double fontSize) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: fontSize)),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    return textPainter.size.height;
  }

  @override
  Widget build(BuildContext context) {
    final altura = measureTextHeight(widget.texto, widget.fontSize ?? 16) + 2;

    if (_centralizar) {
      return Align(
        alignment: widget.alignment,
        child: Text(
          widget.texto,
          style: TextStyle(
            fontSize: widget.fontSize,
            fontWeight: widget.fontWeight,
            color: widget.color,
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: altura,
      child: ListView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          Text(
            widget.texto,
            key: _textKey,
            style: TextStyle(
              fontSize: widget.fontSize,
              fontWeight: widget.fontWeight,
              color: widget.color,
            ),
          ),
          SizedBox(width: widget.blankSpace),
          Text(
            widget.texto,
            style: TextStyle(
              fontSize: widget.fontSize,
              fontWeight: widget.fontWeight,
              color: widget.color,
            ),
          ),
        ],
      ),
    );
  }
}
