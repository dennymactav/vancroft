//import 'package:buddhayana/podo/umat.dart';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class SharePreferences {
  Future setListString(String? name, List data) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> jsonList = data
        .map((item) => json.encode(item))
        .toList();
    prefs.setStringList(name!, jsonList);
  }

  Future<List<String>> getListString(String name) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(name) ?? [];
  }

  Future<bool> setPrefs(String name, dynamic value) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    if (value is String) {
      return prefs.setString(name, value);
    }
    return false;
  }

  Future<bool> setPrefsUser(Map user) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.setString("user", json.encode(user));
  }

  Future<bool> setPrefsData4(Map data) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.setString("step4", json.encode(data));
  }

  Future<bool> setPrefsAccDemo(Map user) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.setString("akun", json.encode(user));
  }

  Future<bool> removePref(String user) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.remove(user);
  }

  Future<bool> removeAll() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.clear();
  }

  Future<Map<dynamic, dynamic>?> getPref(String data) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    Map<dynamic, dynamic> objectUser;

    if (prefs.getString(data) != null) {
      objectUser = json.decode(prefs.getString(data)!);
      //Umat objectUmat =  Umat.fromJson(umat);

      return objectUser;
    } else {
      return null;
    }
  }

  Future<Map<dynamic, dynamic>> getPrefsUser() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    Map<dynamic, dynamic> objectUser;

    if (prefs.getString("user") != null) {
      objectUser = json.decode(prefs.getString('user')!);
      //Umat objectUmat =  Umat.fromJson(umat);

      return objectUser;
    } else {
      return {};
    }
  }

  Future<Map<dynamic, dynamic>?> getPrefsAcc() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    Map<dynamic, dynamic> objectUser;

    if (prefs.getString("akun") != null) {
      objectUser = json.decode(prefs.getString('akun')!);
      //Umat objectUmat =  Umat.fromJson(umat);

      return objectUser;
    } else {
      return {};
    }
  }
}
