import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

const cartoApiKey = String.fromEnvironment('CARTO_KEY');

TileLayer appTileLayer() {
  final keySuffix = cartoApiKey.isEmpty ? '' : '?key=$cartoApiKey';
  return TileLayer(
    urlTemplate: 'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png$keySuffix',
    userAgentPackageName: 'com.ofrihaviv.bus_watch',
  );
}

class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 6,
      bottom: 6,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          '© OpenStreetMap contributors © CARTO',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.white70),
        ),
      ),
    );
  }
}
