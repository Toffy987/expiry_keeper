import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../firebase_options.dart';
import '../models/item.dart';
import '../models/shopping_entry.dart';

/// แชร์สต็อกในบ้านผ่าน Firestore (มี offline cache ในตัว)
class SyncService {
  FirebaseFirestore? _db;
  String? _code;
  final _subs = <StreamSubscription>[];

  bool get available => _db != null;

  Future<void> init() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _db = FirebaseFirestore.instance;
      if (FirebaseAuth.instance.currentUser == null) {
        try {
          await FirebaseAuth.instance.signInAnonymously();
        } catch (e) {
          debugPrint('anon sign-in later: $e');
        }
      }
    } catch (e) {
      debugPrint('Sync disabled (Firebase not configured): $e');
    }
  }

  CollectionReference<Map<String, dynamic>> _col(String name) =>
      _db!.collection('households').doc(_code).collection(name);

  Future<void> connect(
    String code, {
    required void Function(Item) onItem,
    required void Function(String) onItemRemoved,
    required void Function(ShoppingEntry) onShopping,
    required void Function(String) onShoppingRemoved,
  }) async {
    await disconnect();
    if (_db == null) return;
    _code = code;
    _subs.add(_col('items').snapshots().listen((snap) {
      for (final c in snap.docChanges) {
        if (c.type == DocumentChangeType.removed) {
          onItemRemoved(c.doc.id);
        } else if (c.doc.data() != null) {
          onItem(Item.fromJson(c.doc.data()!));
        }
      }
    }, onError: (e) => debugPrint('sync items: $e')));
    _subs.add(_col('shopping').snapshots().listen((snap) {
      for (final c in snap.docChanges) {
        if (c.type == DocumentChangeType.removed) {
          onShoppingRemoved(c.doc.id);
        } else if (c.doc.data() != null) {
          onShopping(ShoppingEntry.fromJson(c.doc.data()!));
        }
      }
    }, onError: (e) => debugPrint('sync shopping: $e')));
  }

  Future<void> disconnect() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _code = null;
  }

  // ไม่ต้อง await ตอนออฟไลน์ — Firestore จะเข้าคิวแล้วส่งให้เองเมื่อมีเน็ต
  Future<void> pushItem(Item i) async {
    if (_db == null || _code == null) return;
    try {
      await _col('items').doc(i.id).set(i.toJson());
    } catch (e) {
      debugPrint('$e');
    }
  }

  Future<void> deleteItem(String id) async {
    if (_db == null || _code == null) return;
    try {
      await _col('items').doc(id).delete();
    } catch (e) {
      debugPrint('$e');
    }
  }

  Future<void> pushShopping(ShoppingEntry s) async {
    if (_db == null || _code == null) return;
    try {
      await _col('shopping').doc(s.id).set(s.toJson());
    } catch (e) {
      debugPrint('$e');
    }
  }

  Future<void> deleteShopping(String id) async {
    if (_db == null || _code == null) return;
    try {
      await _col('shopping').doc(id).delete();
    } catch (e) {
      debugPrint('$e');
    }
  }
}