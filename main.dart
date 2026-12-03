import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:wifi_iot/wifi_iot.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() => runApp(const CimEnerjiApp());

class CimEnerjiApp extends StatelessWidget {
  const CimEnerjiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CİM ENERJİ - Arslan',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF070B14),
      ),
      home: const RobotKontrolEkrani(),
    );
  }
}

class AslanLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final goldGradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFEF08A), Color(0xFFF59E0B), Color(0xFFB45309)],
    ).createShader(Rect.fromLTWH(0, 0, w, h));

    final fillPaint = Paint()
      ..shader = goldGradient
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..shader = goldGradient
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round;

    final darkBg = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.fill;

    final outerMane = Path()
      ..moveTo(w * 0.5, h * 0.04)
      ..lineTo(w * 0.76, h * 0.14)
      ..lineTo(w * 0.94, h * 0.38)
      ..lineTo(w * 0.88, h * 0.68)
      ..lineTo(w * 0.70, h * 0.90)
      ..lineTo(w * 0.5, h * 0.98)
      ..lineTo(w * 0.30, h * 0.90)
      ..lineTo(w * 0.12, h * 0.68)
      ..lineTo(w * 0.06, h * 0.38)
      ..lineTo(w * 0.24, h * 0.14)
      ..close();

    canvas.drawPath(outerMane, darkBg);
    canvas.drawPath(outerMane, strokePaint);

    final innerFace = Path()
      ..moveTo(w * 0.5, h * 0.15)
      ..lineTo(w * 0.70, h * 0.24)
      ..lineTo(w * 0.80, h * 0.44)
      ..lineTo(w * 0.74, h * 0.66)
      ..lineTo(w * 0.5, h * 0.84)
      ..lineTo(w * 0.26, h * 0.66)
      ..lineTo(w * 0.20, h * 0.44)
      ..lineTo(w * 0.30, h * 0.24)
      ..close();
    canvas.drawPath(innerFace, strokePaint);

    final leftEar = Path()
      ..moveTo(w * 0.26, h * 0.24)
      ..lineTo(w * 0.18, h * 0.12)
      ..lineTo(w * 0.35, h * 0.18)
      ..close();
    final rightEar = Path()
      ..moveTo(w * 0.74, h * 0.24)
      ..lineTo(w * 0.82, h * 0.12)
      ..lineTo(w * 0.65, h * 0.18)
      ..close();
    canvas.drawPath(leftEar, fillPaint);
    canvas.drawPath(rightEar, fillPaint);

    final leftEye = Path()
      ..moveTo(w * 0.30, h * 0.42)
      ..lineTo(w * 0.44, h * 0.47)
      ..lineTo(w * 0.34, h * 0.50)
      ..close();
    final rightEye = Path()
      ..moveTo(w * 0.70, h * 0.42)
      ..lineTo(w * 0.56, h * 0.47)
      ..lineTo(w * 0.66, h * 0.50)
      ..close();
    canvas.drawPath(leftEye, fillPaint);
    canvas.drawPath(rightEye, fillPaint);

    final nose = Path()
      ..moveTo(w * 0.43, h * 0.58)
      ..lineTo(w * 0.57, h * 0.58)
      ..lineTo(w * 0.50, h * 0.66)
      ..close();
    canvas.drawPath(nose, fillPaint);

    final mouth = Path()
      ..moveTo(w * 0.50, h * 0.66)
      ..lineTo(w * 0.50, h * 0.74)
      ..moveTo(w * 0.38, h * 0.76)
      ..quadraticBezierTo(w * 0.50, h * 0.70, w * 0.62, h * 0.76);
    canvas.drawPath(mouth, strokePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class RobotKontrolEkrani extends StatefulWidget {
  const RobotKontrolEkrani({super.key});

  @override
  State<RobotKontrolEkrani> createState() => _RobotKontrolEkraniState();
}

class _RobotKontrolEkraniState extends State<RobotKontrolEkrani> {
  WebSocketChannel? _channel;
  bool _bagli = false;
  String _bagliAg = "Bağlı Değil";
  bool _kontrolSekmesi = false;

  // Gerçek Wi-Fi Tarama
  List<WiFiAccessPoint> _etraftakiAglar = [];
  bool _taraniyor = false;
  String _taramaDurumMesaji = "";

  // YALNIZCA ESP32'DEN GELEN GERÇEK VERİLERLE GÜNCELLENEN DURUMLAR (Sahte veri yok)
  int _pil = 0;
  bool _espCalisiyor = false;
  bool _btsSolCalisiyor = false;
  bool _btsSagCalisiyor = false;
  bool _fircaVeSuCalisiyor = false;
  bool _onLazerAlarm = false;
  bool _arkaLazerAlarm = false;
  String _espAktifMod = "DUR"; // ESP32'den gelen gerçek sürüş durumu
  String _espAktifHiz = "ORTA"; // ESP32'den gelen gerçek hız kademesi

  // Anlık Dokunma Geri Bildirimi (Parmağın ekrana değdiğini gösterir)
  String _basiliButon = "";

  // Süre Sayacı (Sadece ESP32 bağlıyken çalışır)
  int _saniye = 0;
  Timer? _sureSayaci;
  Timer? _alarmSesTimer;
  String _sonBilgi = "ESP32 Wi-Fi bağlantısı bekleniyor";

  @override
  void initState() {
    super.initState();
    _sureSayaci = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted && _bagli) {
        setState(() => _saniye++);
      }
    });
  }

  @override
  void dispose() {
    _sureSayaci?.cancel();
    _alarmSesTimer?.cancel();
    _channel?.sink.close();
    super.dispose();
  }

  Future<void> _tuuTuuTuuSesCal() async {
    for (int i = 0; i < 3; i++) {
      if (!_onLazerAlarm && !_arkaLazerAlarm) break;
      await SystemSound.play(SystemSoundType.alert);
      await HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 280));
    }
  }

  void _espLazerVerisiIsle(bool onLazer, bool arkaLazer) {
    bool yeniAlarmVar = onLazer || arkaLazer;
    bool oncekiAlarmVardi = _onLazerAlarm || _arkaLazerAlarm;

    setState(() {
      _onLazerAlarm = onLazer;
      _arkaLazerAlarm = arkaLazer;
    });

    if (yeniAlarmVar && !oncekiAlarmVardi) {
      _tuuTuuTuuSesCal();
      _alarmSesTimer?.cancel();
      _alarmSesTimer = Timer.periodic(const Duration(milliseconds: 1600), (_) {
        if (_onLazerAlarm || _arkaLazerAlarm) {
          _tuuTuuTuuSesCal();
        } else {
          _alarmSesTimer?.cancel();
        }
      });
    } else if (!yeniAlarmVar) {
      _alarmSesTimer?.cancel();
    }
  }

  // TELEFONUN GERÇEK WI-FI DONANIMI İLE ETRAFTAKİ AĞLARI TARA
  Future<void> _gercekWifiTara(StateSetter? modalSetState) async {
    setState(() {
      _taraniyor = true;
      _etraftakiAglar = [];
      _taramaDurumMesaji = "Etraftaki Wi-Fi ağları taranıyor...";
    });
    if (modalSetState != null) modalSetState(() {});

    final canScan = await WiFiScan.instance.canStartScan(askPermissions: true);
    if (canScan != CanStartScan.yes) {
      setState(() {
        _taraniyor = false;
        _taramaDurumMesaji = "Konum (GPS) ve Wi-Fi iznini açın.";
      });
      if (modalSetState != null) modalSetState(() {});
      return;
    }

    await WiFiScan.instance.startScan();
    await Future.delayed(const Duration(seconds: 3));

    final canGet = await WiFiScan.instance.canGetScannedResults(askPermissions: true);
    if (canGet == CanGetScannedResults.yes) {
      final sonuclar = await WiFiScan.instance.getScannedResults();
      final temizListe = sonuclar.where((ap) => ap.ssid.trim().isNotEmpty).toList()
        ..sort((a, b) => b.level.compareTo(a.level));

      setState(() {
        _etraftakiAglar = temizListe;
        _taraniyor = false;
        _taramaDurumMesaji = temizListe.isEmpty
            ? "Etrafta aktif Wi-Fi ağı bulunamadı."
            : "${temizListe.length} ağ bulundu.";
      });
    } else {
      setState(() {
        _taraniyor = false;
        _taramaDurumMesaji = "Tarama sonuçlarına erişilemedi.";
      });
    }
    if (modalSetState != null) modalSetState(() {});
  }

  Future<void> _agaVeRobotaBaglan(WiFiAccessPoint ap) async {
    String sifre = "";
    if (ap.capabilities.contains("WPA") || ap.capabilities.contains("WEP")) {
      final girilenSifre = await _sifreSorDialog(ap.ssid);
      if (girilenSifre == null) return;
      sifre = girilenSifre;
    }

    if (!mounted) return;
    Navigator.pop(context);

    setState(() => _sonBilgi = "${ap.ssid} ağına bağlanılıyor...");

    bool wifiBaglandi = await WiFiForIoTPlugin.connect(
      ap.ssid,
      password: sifre.isEmpty ? null : sifre,
      security: sifre.isEmpty ? NetworkSecurity.NONE : NetworkSecurity.WPA,
      joinOnce: true,
    );

    if (!wifiBaglandi) {
      _verileriSifirla("${ap.ssid} Wi-Fi ağına bağlanılamadı.");
      return;
    }

    await WiFiForIoTPlugin.forceWifiUsage(true);

    try {
      _channel?.sink.close();
      final ws = WebSocketChannel.connect(Uri.parse('ws://192.168.4.1:81'));
      await ws.ready.timeout(const Duration(seconds: 3));

      setState(() {
        _channel = ws;
        _bagli = true;
        _espCalisiyor = true;
        _bagliAg = ap.ssid;
        _saniye = 0;
        _sonBilgi = "ESP32 Bağlandı (${ap.ssid}) - Canlı veri bekleniyor";
      });

      // ESP32'den ilk açılışta güncel durum paketini iste
      ws.sink.add("DURUM_SOR");

      // SADECE ESP32'DEN GELEN VERİLERİ OKU VE EKRANA YANSIT
      ws.stream.listen(
        (msg) {
          try {
            final d = jsonDecode(msg);
            setState(() {
              if (d.containsKey('pil')) _pil = (d['pil'] as num).toInt();
              if (d.containsKey('esp')) _espCalisiyor = d['esp'] == true;
              if (d.containsKey('bts_sol')) _btsSolCalisiyor = d['bts_sol'] == true;
              if (d.containsKey('bts_sag')) _btsSagCalisiyor = d['bts_sag'] == true;
              if (d.containsKey('firca_su')) _fircaVeSuCalisiyor = d['firca_su'] == true;
              if (d.containsKey('mod')) _espAktifMod = d['mod'].toString();
              if (d.containsKey('hiz')) _espAktifHiz = d['hiz'].toString();
              _sonBilgi = "ESP32 Canlı Veri Alındı";
            });

            if (d.containsKey('on_lazer') || d.containsKey('arka_lazer')) {
              _espLazerVerisiIsle(
                d['on_lazer'] == true,
                d['arka_lazer'] == true,
              );
            }
          } catch (_) {
            setState(() => _sonBilgi = "ESP32 Mesajı: $msg");
          }
        },
        onDone: () => _verileriSifirla("ESP32 bağlantısı kesildi"),
        onError: (_) => _verileriSifirla("ESP32 veri hatası"),
      );
    } catch (e) {
      _verileriSifirla("${ap.ssid} ağına bağlanıldı ama ESP32 yanıt vermedi.");
    }
  }

  // BAĞLANTI YOKSA VEYA KOPARSA TÜM GÖSTERGELERİ "ÇALIŞMIYOR" YAP
  void _verileriSifirla(String mesaj) {
    if (!mounted) return;
    _alarmSesTimer?.cancel();
    setState(() {
      _bagli = false;
      _bagliAg = "Bağlı Değil";
      _pil = 0;
      _espCalisiyor = false;
      _btsSolCalisiyor = false;
      _btsSagCalisiyor = false;
      _fircaVeSuCalisiyor = false;
      _onLazerAlarm = false;
      _arkaLazerAlarm = false;
      _espAktifMod = "DUR";
      _sonBilgi = mesaj;
    });
  }

  Future<String?> _sifreSorDialog(String ssid) async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF111827),
        title: Text("$ssid Şifresi", style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: controller,
          obscureText: true,
          decoration: const InputDecoration(hintText: "Wi-Fi şifresini girin"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text("İptal")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text("Bağlan"),
          ),
        ],
      ),
    );
  }

  // SADECE ESP32'YE KOMUT YOLLAR (Kendi kendine ekrandaki "Çalışıyor" yazısını değiştirmez!)
  void _espKomutGonder(String komut) {
    if (!_bagli || _channel == null) {
      setState(() {
        _sonBilgi = "ESP32 bağlı değil! ($komut gönderilemedi)";
      });
      return;
    }

    try {
      _channel!.sink.add(komut);
      setState(() {
        _sonBilgi = "ESP32'ye emir iletildi ➔ $komut (Onay bekleniyor)";
      });
    } catch (_) {
      _verileriSifirla("Komut gönderilirken bağlantı koptu");
    }
  }

  // Ortak Buton: ESP32'den gelen mevcut moda göre ya başlatma ya durdurma emri yollar
  void _ortakKomutGonder(String hedefMod) {
    if (_espAktifMod == hedefMod) {
      _espKomutGonder("DUR");
    } else {
      _espKomutGonder(hedefMod);
    }
  }

  void _wifiPenceresiAc() {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!_taraniyor && _etraftakiAglar.isEmpty && _taramaDurumMesaji.isEmpty) {
            Future.microtask(() => _gercekWifiTara(setModalState));
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF0F172A),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Etraftaki Wi-Fi Ağları", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                IconButton(
                  icon: const Icon(Icons.refresh, color: Colors.greenAccent),
                  onPressed: _taraniyor ? null : () => _gercekWifiTara(setModalState),
                )
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 270,
              child: _taraniyor
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(color: Colors.amber),
                        const SizedBox(height: 12),
                        Text(_taramaDurumMesaji, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
                      ],
                    )
                  : _etraftakiAglar.isEmpty
                      ? Center(child: Text(_taramaDurumMesaji, textAlign: TextAlign.center))
                      : ListView.separated(
                          itemCount: _etraftakiAglar.length,
                          separatorBuilder: (_, __) => const Divider(color: Colors.white12, height: 1),
                          itemBuilder: (_, i) {
                            final ap = _etraftakiAglar[i];
                            return ListTile(
                              leading: const Icon(Icons.wifi, color: Colors.greenAccent),
                              title: Text(ap.ssid, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text("${ap.level} dBm"),
                              onTap: () => _agaVeRobotaBaglan(ap),
                            );
                          },
                        ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            children: [
              // ÜST BAŞLIK: CİM ENERJİ + ASLAN LOGOSU + BAĞLAN & KONTROL BUTONLARI
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          "CİM ENERJİ",
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1),
                        ),
                        const SizedBox(width: 10),
                        CustomPaint(size: const Size(38, 38), painter: AslanLogoPainter()),
                        const SizedBox(width: 6),
                        const Text(
                          '"Aslan"',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFFBBF24)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.wifi, size: 17),
                            label: Text(_bagli ? "Bağlı" : "Bağlan",
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _bagli ? const Color(0xFF16A34A) : const Color(0xFF1E293B),
                              foregroundColor: Colors.white,
                              side: BorderSide(color: _bagli ? Colors.greenAccent : Colors.amber, width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () {
                              _taramaDurumMesaji = "";
                              _wifiPenceresiAc();
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: Icon(_kontrolSekmesi ? Icons.dashboard_rounded : Icons.gamepad_rounded, size: 17),
                            label: Text(_kontrolSekmesi ? "Ana Ekran" : "Kontrol",
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _kontrolSekmesi ? const Color(0xFF16A34A) : const Color(0xFF1E293B),
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                  color: _kontrolSekmesi ? Colors.greenAccent : Colors.white24, width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () => setState(() => _kontrolSekmesi = !_kontrolSekmesi),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // PİL SEVİYESİ (ESP32'den gelir) & ÇALIŞMA SÜRESİ
              Row(
                children: [
                  Expanded(
                    child: _telemetriKutu(
                      "Pil Seviyesi",
                      _bagli ? "%$_pil" : "%0 (--)",
                      Icons.battery_charging_full,
                      _bagli ? Colors.greenAccent : Colors.white38,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _telemetriKutu(
                      "Çalışma Süresi",
                      "${(_saniye ~/ 60).toString().padLeft(2, '0')}:${(_saniye % 60).toString().padLeft(2, '0')}",
                      Icons.timer_outlined,
                      _bagli ? Colors.greenAccent : Colors.white38,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // ANA EKRAN VEYA KONTROL EKRANI
              Expanded(child: _kontrolSekmesi ? _kontrolSayfasi() : _anaDurumSayfasi()),

              const SizedBox(height: 6),
              // ALT BİLGİ ŞERİDİ
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white10),
                ),
                child: Text(
                  "Ağ: $_bagliAg  |  $_sonBilgi",
                  style: TextStyle(fontSize: 11, color: _bagli ? Colors.greenAccent : Colors.amber),
                  overflow: TextOverflow.ellipsis,
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _telemetriKutu(String baslik, String deger, IconData ikon, Color renk) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          Icon(ikon, color: renk, size: 26),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(baslik, style: const TextStyle(fontSize: 11, color: Colors.white60, fontWeight: FontWeight.bold)),
              Text(deger, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            ],
          ),
        ],
      ),
    );
  }

  // 1. SAYFA: YALNIZCA ESP32'DEN GELEN VERİLERLE DOLAN DURUM EKRANI
  Widget _anaDurumSayfasi() {
    bool basiliFircaCalistir = _basiliButon == "FIRCA_SU_BASLAT";
    bool basiliFircaDurdur = _basiliButon == "FIRCA_SU_DURDUR";

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // ROBOT ANLIK DURUM KUTUSU (Yalnızca ESP32 verisiyle "Çalışıyor" olur)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Robot Anlık Durum (ESP32 Canlı Veri)",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.amber),
              ),
              const Divider(color: Colors.white12, height: 14),
              _durumSatiri("ESP32", _espCalisiyor),
              const SizedBox(height: 7),
              _durumSatiri("BTS Sol Motor", _btsSolCalisiyor),
              const SizedBox(height: 7),
              _durumSatiri("BTS Sağ Motor", _btsSagCalisiyor),
              const SizedBox(height: 7),
              _durumSatiri("Fırça ve Su Sistemi", _fircaVeSuCalisiyor),
            ],
          ),
        ),

        // FIRÇA VE SU ÇALIŞTIR / DURDUR BUTONLARI (ESP32'ye komut yollar, ESP32 onaylarsa yeşil olur)
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTapDown: (_) => setState(() => _basiliButon = "FIRCA_SU_BASLAT"),
                onTapUp: (_) {
                  setState(() => _basiliButon = "");
                  _espKomutGonder("FIRCA_SU_BASLAT");
                },
                onTapCancel: () => setState(() => _basiliButon = ""),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 90),
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                  decoration: BoxDecoration(
                    color: (_fircaVeSuCalisiyor || basiliFircaCalistir)
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _fircaVeSuCalisiyor ? Colors.greenAccent : Colors.white24,
                      width: _fircaVeSuCalisiyor ? 2 : 1,
                    ),
                  ),
                  child: Text(
                    _fircaVeSuCalisiyor ? "Fırça ve Su\n(ESP32: ÇALIŞIYOR)" : "Fırça ve Su\nÇalıştır",
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTapDown: (_) => setState(() => _basiliButon = "FIRCA_SU_DURDUR"),
                onTapUp: (_) {
                  setState(() => _basiliButon = "");
                  _espKomutGonder("FIRCA_SU_DURDUR");
                },
                onTapCancel: () => setState(() => _basiliButon = ""),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                  decoration: BoxDecoration(
                    color: basiliFircaDurdur ? const Color(0xFFDC2626) : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.redAccent.withOpacity(0.6)),
                  ),
                  child: const Text(
                    "Fırça ve Su\nDurdur",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                ),
              ),
            ),
          ],
        ),

        // ÖN LAZER & ARKA LAZER KUTULARI (Yalnızca ESP32'den alarm gelirse kırmızı yanar ve Tüü Tüü Tüü çalar)
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: (_onLazerAlarm || _arkaLazerAlarm) ? Colors.redAccent : Colors.white12,
              width: (_onLazerAlarm || _arkaLazerAlarm) ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: _onLazerAlarm ? const Color(0xFFDC2626) : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _onLazerAlarm ? Colors.redAccent.shade100 : Colors.white24,
                      width: _onLazerAlarm ? 2.5 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text("Ön Lazer", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      const SizedBox(height: 3),
                      Text(
                        !_bagli
                            ? "Veri Bekleniyor"
                            : (_onLazerAlarm ? "ALGILADI! (TÜÜ TÜÜ TÜÜ)" : "Normal"),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: !_bagli
                              ? Colors.white38
                              : (_onLazerAlarm ? Colors.yellowAccent : Colors.greenAccent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: _arkaLazerAlarm ? const Color(0xFFDC2626) : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _arkaLazerAlarm ? Colors.redAccent.shade100 : Colors.white24,
                      width: _arkaLazerAlarm ? 2.5 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text("Arka Lazer", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      const SizedBox(height: 3),
                      Text(
                        !_bagli
                            ? "Veri Bekleniyor"
                            : (_arkaLazerAlarm ? "ALGILADI! (TÜÜ TÜÜ TÜÜ)" : "Normal"),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: !_bagli
                              ? Colors.white38
                              : (_arkaLazerAlarm ? Colors.yellowAccent : Colors.greenAccent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _durumSatiri(String bilesen, bool calisiyorMu) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text("$bilesen  ➔", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: calisiyorMu ? const Color(0xFF16A34A).withOpacity(0.25) : Colors.white10,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: calisiyorMu ? Colors.greenAccent : Colors.white24),
          ),
          child: Text(
            calisiyorMu ? "Çalışıyor" : "Çalışmıyor",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: calisiyorMu ? Colors.greenAccent : Colors.white54,
            ),
          ),
        ),
      ],
    );
  }

  // 2. SAYFA: KONTROL SAYFASI (Sadece ESP32'ye komut yollar ve ESP32'den gelen aktif durumu yeşil yakar)
  Widget _kontrolSayfasi() {
    bool stopBasili = _basiliButon == "STOP";
    bool devamAktif = _espAktifMod == "OTONOM";
    bool ortakIleriAktif = _espAktifMod == "ORTAK_ILERI";
    bool ortakGeriAktif = _espAktifMod == "ORTAK_GERI";

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // 1. SATIR: STOP & DEVAM
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTapDown: (_) => setState(() => _basiliButon = "STOP"),
                onTapUp: (_) {
                  setState(() => _basiliButon = "");
                  _espKomutGonder("STOP");
                },
                onTapCancel: () => setState(() => _basiliButon = ""),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 80),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    color: stopBasili ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: stopBasili ? Colors.greenAccent : Colors.redAccent, width: 2),
                  ),
                  child: const Text(
                    "STOP",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTapDown: (_) => setState(() => _basiliButon = "DEVAM_BASLAT"),
                onTapUp: (_) {
                  setState(() => _basiliButon = "");
                  _espKomutGonder("DEVAM_BASLAT");
                },
                onTapCancel: () => setState(() => _basiliButon = ""),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    color: (devamAktif || _basiliButon == "DEVAM_BASLAT")
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: devamAktif ? Colors.greenAccent : Colors.white24, width: 2),
                  ),
                  child: Text(
                    devamAktif ? "Devam (Aktif)" : "Devam",
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ),
          ],
        ),

        // 2. SATIR: SOL MOTOR & SAĞ MOTOR (Basılı Tutulduğu Sürece ESP32'ye Emri Yollar)
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF111827),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  children: [
                    const Text("Sol Motor", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.amber)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _motorYonButon("İleri", Icons.arrow_drop_up_rounded, "SOL_ILERI", yukariMi: true),
                        const SizedBox(width: 6),
                        _motorYonButon("Geri", Icons.arrow_drop_down_rounded, "SOL_GERI", yukariMi: false),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF111827),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  children: [
                    const Text("Sağ Motor", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.amber)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _motorYonButon("İleri", Icons.arrow_drop_up_rounded, "SAG_ILERI", yukariMi: true),
                        const SizedBox(width: 6),
                        _motorYonButon("Geri", Icons.arrow_drop_down_rounded, "SAG_GERI", yukariMi: false),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // 3. SATIR: ORTAK BUTON (Üstte İleri, Altta Geri)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            children: [
              const Text("Ortak Buton", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white70)),
              const SizedBox(height: 6),
              GestureDetector(
                onTapDown: (_) => setState(() => _basiliButon = "ORTAK_ILERI"),
                onTapUp: (_) {
                  setState(() => _basiliButon = "");
                  _ortakKomutGonder("ORTAK_ILERI");
                },
                onTapCancel: () => setState(() => _basiliButon = ""),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: (ortakIleriAktif || _basiliButon == "ORTAK_ILERI")
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF1E293B),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    border: Border.all(
                      color: ortakIleriAktif ? Colors.greenAccent : Colors.white24,
                      width: ortakIleriAktif ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.keyboard_arrow_up_rounded, size: 24),
                      Text(ortakIleriAktif ? "İleri (ESP32: Aktif)" : "İleri",
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              GestureDetector(
                onTapDown: (_) => setState(() => _basiliButon = "ORTAK_GERI"),
                onTapUp: (_) {
                  setState(() => _basiliButon = "");
                  _ortakKomutGonder("ORTAK_GERI");
                },
                onTapCancel: () => setState(() => _basiliButon = ""),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: (ortakGeriAktif || _basiliButon == "ORTAK_GERI")
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF1E293B),
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                    border: Border.all(
                      color: ortakGeriAktif ? Colors.greenAccent : Colors.white24,
                      width: ortakGeriAktif ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(ortakGeriAktif ? "Geri (ESP32: Aktif)" : "Geri",
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // 4. SATIR: 3 KADEMELİ HIZ BUTONLARI
        Row(
          children: [
            _hizButon("Hız Max", "MAX"),
            const SizedBox(width: 8),
            _hizButon("Hız Orta", "ORTA"),
            const SizedBox(width: 8),
            _hizButon("Hız Düşük", "DUSUK"),
          ],
        ),
      ],
    );
  }

  Widget _motorYonButon(String etiket, IconData ikon, String komut, {required bool yukariMi}) {
    bool aktif = (_espAktifMod == komut) || (_basiliButon == komut);
    return Expanded(
      child: GestureDetector(
        onTapDown: (_) {
          setState(() => _basiliButon = komut);
          _espKomutGonder(komut);
        },
        onTapUp: (_) {
          setState(() => _basiliButon = "");
          _espKomutGonder("DUR");
        },
        onTapCancel: () {
          setState(() => _basiliButon = "");
          _espKomutGonder("DUR");
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: aktif ? const Color(0xFF16A34A) : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _espAktifMod == komut ? Colors.greenAccent : Colors.white24, width: 1.5),
          ),
          child: Column(
            children: [
              if (yukariMi) Icon(ikon, size: 22, color: aktif ? Colors.white : Colors.greenAccent),
              Text(etiket, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
              if (!yukariMi) Icon(ikon, size: 22, color: aktif ? Colors.white : Colors.amber),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hizButon(String etiket, String kod) {
    bool secili = (_bagli && _espAktifHiz == kod) || (_basiliButon == "HIZ_$kod");
    return Expanded(
      child: GestureDetector(
        onTapDown: (_) => setState(() => _basiliButon = "HIZ_$kod"),
        onTapUp: (_) {
          setState(() => _basiliButon = "");
          _espKomutGonder("HIZ_$kod");
        },
        onTapCancel: () => setState(() => _basiliButon = ""),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: secili ? const Color(0xFF16A34A) : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: (_bagli && _espAktifHiz == kod) ? Colors.greenAccent : Colors.white24, width: 1.5),
          ),
          child: Text(
            etiket,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          ),
        ),
      ),
    );
  }
}
