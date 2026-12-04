import 'package:flutter/material.dart';

import '../models/zone_model.dart';
import '../services/api_service.dart';

class AppProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  Map<String, dynamic>? status;
  List<ZoneModel> zones = [];
  Map<String, dynamic>? modelRegistry;
  Map<String, dynamic>? modelMetrics;

  ZoneModel? focusedZone;
  int desiredTabIndex = 0;

  bool isLoadingStatus = false;
  bool isLoadingZones = false;
  bool isLoadingModelRegistry = false;

  String? statusError;
  String? zonesError;
  String? modelRegistryError;

  Future<void> loadInitialData() async {
    await Future.wait([loadStatus(), loadZones(), loadModelRegistry()]);
  }

  DateTime? lastRefreshedAt;

  /// Ortak yenileme: katalog + bolge risk verisi + model kaydini gunceller.
  /// Cache politikasina ApiService uyar ve son guncelleme zamanini isaretler.
  Future<void> refreshAll() async {
    await Future.wait([loadStatus(), loadZones(), loadModelRegistry()]);
    lastRefreshedAt = DateTime.now();
    notifyListeners();
  }

  Future<void> loadStatus() async {
    isLoadingStatus = true;
    statusError = null;
    notifyListeners();

    try {
      status = await _apiService.fetchStatus();
    } catch (e) {
      statusError = e.toString();
    } finally {
      isLoadingStatus = false;
      notifyListeners();
    }
  }

  Future<void> loadZones() async {
    isLoadingZones = true;
    zonesError = null;
    notifyListeners();

    try {
      zones = await _apiService.fetchZones();
    } catch (e) {
      zonesError = e.toString();
    } finally {
      isLoadingZones = false;
      notifyListeners();
    }
  }

  Future<void> loadModelRegistry() async {
    isLoadingModelRegistry = true;
    modelRegistryError = null;
    notifyListeners();

    try {
      modelRegistry = await _apiService.fetchModelRegistry();
      // Also fetch default metrics (5-fold-cv)
      modelMetrics = await _apiService.fetchModelMetrics(method: '5-fold-cv');
    } catch (e) {
      modelRegistryError = e.toString();
    } finally {
      isLoadingModelRegistry = false;
      notifyListeners();
    }
  }

  void focusOnMap(ZoneModel zone) {
    focusedZone = zone;
    desiredTabIndex = 2;
    notifyListeners();
  }

  void goToLiveTab() {
    desiredTabIndex = 3;
    notifyListeners();
  }

  void goToMapTab() {
    desiredTabIndex = 2;
    notifyListeners();
  }

  void clearFocus() {
    focusedZone = null;
    notifyListeners();
  }

  void consumeTabRequest() {
    desiredTabIndex = 0;
    notifyListeners();
  }
}
