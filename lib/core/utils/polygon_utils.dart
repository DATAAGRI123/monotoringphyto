import 'dart:math';
import 'package:latlong2/latlong.dart';

class PolygonUtils {
  /// Calcule la superficie d'un polygone en hectares
  /// Utilise la formule de Shoelace (Gauss)
  static double calculateArea(List<LatLng> points) {
    if (points.length < 3) return 0.0;

    // Convert to approximate planar coordinates (meters)
    final List<List<double>> coords = points.map((p) {
      final x = p.longitude * cos(p.latitude * pi / 180) * 111320;
      final y = p.latitude * 110540;
      return [x, y];
    }).toList();

    double area = 0.0;
    final int n = coords.length;
    for (int i = 0; i < n; i++) {
      final j = (i + 1) % n;
      area += coords[i][0] * coords[j][1];
      area -= coords[j][0] * coords[i][1];
    }
    area = area.abs() / 2.0;
    // Convert m² to hectares
    return area / 10000;
  }

  /// Vérifie si un point est à l'intérieur d'un polygone
  /// Algorithme Ray Casting (Point-In-Polygon)
  static bool isPointInPolygon(LatLng point, List<LatLng> polygon) {
    if (polygon.length < 3) return false;

    final double px = point.longitude;
    final double py = point.latitude;
    bool inside = false;
    int j = polygon.length - 1;

    for (int i = 0; i < polygon.length; i++) {
      final double xi = polygon[i].longitude;
      final double yi = polygon[i].latitude;
      final double xj = polygon[j].longitude;
      final double yj = polygon[j].latitude;

      final bool intersect = ((yi > py) != (yj > py)) &&
          (px < (xj - xi) * (py - yi) / (yj - yi) + xi);
      if (intersect) inside = !inside;
      j = i;
    }
    return inside;
  }

  /// Calcule le centroïde d'un polygone
  static LatLng calculateCentroid(List<LatLng> points) {
    if (points.isEmpty) return const LatLng(0, 0);
    double lat = 0, lng = 0;
    for (final p in points) {
      lat += p.latitude;
      lng += p.longitude;
    }
    return LatLng(lat / points.length, lng / points.length);
  }

  /// Convertit une liste de LatLng en JSON string
  static String pointsToJson(List<LatLng> points) {
    final list = points.map((p) => '${p.latitude},${p.longitude}').join(';');
    return list;
  }

  /// Convertit un JSON string en liste de LatLng
  static List<LatLng> jsonToPoints(String json) {
    if (json.isEmpty) return [];
    return json.split(';').map((s) {
      final parts = s.split(',');
      if (parts.length != 2) return null;
      final lat = double.tryParse(parts[0]);
      final lng = double.tryParse(parts[1]);
      if (lat == null || lng == null) return null;
      return LatLng(lat, lng);
    }).whereType<LatLng>().toList();
  }

  /// Distance entre deux points en mètres (Haversine)
  static double distanceBetween(LatLng a, LatLng b) {
    const R = 6371000.0;
    final lat1 = a.latitude * pi / 180;
    final lat2 = b.latitude * pi / 180;
    final dLat = (b.latitude - a.latitude) * pi / 180;
    final dLon = (b.longitude - a.longitude) * pi / 180;

    final x = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(x), sqrt(1 - x));
    return R * c;
  }
}
