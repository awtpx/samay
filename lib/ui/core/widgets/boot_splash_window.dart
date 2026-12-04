import 'package:flutter/material.dart';

class BootSplashWindow extends StatelessWidget {
  const BootSplashWindow({super.key, this.textStyle});

  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      child: SafeArea(
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(height: 24),
              Image.asset(
                'assets/images/splash-icon.png',
                width: 132,
                height: 132,
                fit: BoxFit.contain,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Text(
                  'Powered by Fast Anchors Projects',
                  style:
                      textStyle ??
                      const TextStyle(
                        color: Color(0xFFA1A1AA),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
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
