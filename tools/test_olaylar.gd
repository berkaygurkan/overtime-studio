extends SceneTree
## Olaylar birim testi (headless): godot --headless --path . --script res://tools/test_olaylar.gd
## v7: yanlış "bitti" bildirimleri yok (ara turlar, işçi açıp bırakan tur, uzun komut, tamamlanmamış plan), 20 sn doğrulama gecikmesi.
var hata := 0

func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)

## Müdür sözlüğü (okuyucunun ürettiği alanlarla).
func _m(durum: String, ek := {}) -> Dictionary:
	var m := {
		"id": "m1", "title": "Oturum 1", "state": durum, "last_active": 100.0, "workers": [], "plan_done": 0, "plan_total": 0,
		"tur_bitti": durum != "working", "son_tur_kaynak": "insan", "son_tur_wrapup": false, "son_tur_soru": "", "soru": "", "recap": "",
		"bekleyen_arac": false, "guncel_is": "x",
	}
	m.merge(ek, true)
	return m

func _v(m: Dictionary, workers := []) -> Dictionary:
	var mm := m.duplicate(true)
	if not workers.is_empty():
		mm["workers"] = workers
	return {"now": 1000.0, "floors": [{"key": "Sirket A", "name": "Sirket A", "managers": [mm]}]}

func _w(durum: String) -> Dictionary:
	return {"id": "w1", "type": "asset-ustasi", "model": "sonnet", "state": durum, "started": 400.0, "last_active": 700.0, "tool_count": 23, "desc": "iş"}

func _turler(l: Array) -> Array:
	var t: Array = []
	for o in l:
		t.append(o["tur"])
	return t

func _yeni(dogrulama := 20.0) -> Olaylar:
	var o := Olaylar.new()
	o.dogrulama_sn = dogrulama
	return o

## v10.5.1: fikstürden (tests/fixtures/olay_turu) okuyucu özeti -> müdür sözlüğü (okuyucunun bildirimle ilgili alanları)
func _fikstur(ad: String, ek := {}) -> Dictionary:
	var satirlar := FileAccess.get_file_as_string("res://tests/fixtures/olay_turu/" + ad).split("
", false)
	var o := Okuyucu._oturum_ozeti(satirlar)
	var m := {"id": ad, "title": ad, "state": "idle", "last_active": float(o["son_ts"]), "workers": [], "plan_done": 0, "plan_total": 0,
		"tur_bitti": o["tur_bitti"], "son_tur_kaynak": o["son_tur_kaynak"], "son_tur_wrapup": o["son_tur_wrapup"], "son_tur_soru": o["son_tur_soru"],
		"son_tur_metin_soru": o["son_tur_metin_soru"], "wrapup_kullanir": o["wrapup_hic"], "soru": "", "recap": "",
		"bekleyen_arac": bool(o["bekleyen_arac"]) or bool(o["bekleyen_arka"]), "guncel_is": "x", "son_mesaj": o["son_tur_metin"]}
	m.merge(ek, true)
	return m

func _v1051() -> void:
	# ---- (j) v10.5.1: olay tetikli (görev/peer/alt oturum) wrap_up'sız tur 3 dk durunca bildirilir
	var g := _m("idle", {"son_tur_kaynak": "gorev", "last_active": 100.0})
	esit("(j) görev turu düz metin, 2 dk sessiz -> yok", Olaylar.bildirim_turu(g, 220.0), "")
	esit("(j) görev turu düz metin, 3 dk sessiz -> bitti", Olaylar.bildirim_turu(g, 280.0), "bitti")
	esit("(j) görev turu, 31 dk sessiz (eski tur) -> yok", Olaylar.bildirim_turu(g, 100.0 + 1860.0), "")
	esit("(j) simdi verilmezse eski kural (yok)", Olaylar.bildirim_turu(g), "")
	esit("(j) görev turu örtük soru -> bekliyor", Olaylar.bildirim_turu(_m("idle", {"son_tur_kaynak": "gorev", "last_active": 100.0, "son_tur_metin_soru": "istersen söyle"}), 300.0), "bekliyor")
	esit("(j) bekleyen araç/arka plan işi -> yok", Olaylar.bildirim_turu(_m("working", {"tur_bitti": true, "son_tur_kaynak": "gorev", "last_active": 100.0, "bekleyen_arac": true}), 400.0), "")
	esit("(j) çalışan işçi -> yok", Olaylar.bildirim_turu(_m("delegating", {"son_tur_kaynak": "gorev", "last_active": 100.0, "workers": [_w("working")]}), 400.0), "")
	esit("(j) torun_etkin -> bitti yok", Olaylar.bildirim_turu(_m("idle", {"son_tur_kaynak": "gorev", "last_active": 100.0, "torun_etkin": true}), 400.0), "")
	esit("(j) torun_etkin ama soru -> bekliyor", Olaylar.bildirim_turu(_m("idle", {"son_tur_kaynak": "gorev", "last_active": 100.0, "torun_etkin": true, "son_tur_metin_soru": "Ekleyeyim mi?"}), 400.0), "bekliyor")
	esit("(j) tur bitmedi -> yok", Olaylar.bildirim_turu(_m("working", {"son_tur_kaynak": "gorev", "last_active": 100.0}), 400.0), "")
	esit("(j) eski sözlük (son_tur_wrapup yok) -> yok", Olaylar.bildirim_turu({"state": "idle", "tur_bitti": true, "workers": [], "son_tur_kaynak": "gorev", "last_active": 100.0}, 400.0), "")
	# karsilastir: 3 dk sınırını geçince bir kez, 20 sn doğrulamayla
	var o := _yeni()
	var v := _v(_m("working", {"last_active": 850.0}))
	o.karsilastir(v, 0)
	var gt := _m("idle", {"son_tur_kaynak": "gorev", "last_active": 900.0, "son_mesaj": "O süreçler benim değil."})
	var vg := _v(gt)
	esit("(j) karsilastir: 100 sn sessiz -> olay yok", o.karsilastir(vg, 1000).size(), 0)
	vg["now"] = 1085.0
	o.karsilastir(vg, 90000)
	vg["now"] = 1110.0
	var l := o.karsilastir(vg, 111000)
	esit("(j) karsilastir: 3 dk + 20 sn -> bitti", _turler(l), ["bitti"])
	esit("(j) metin: düz cevap", l[0]["metin"] if l.size() > 0 else "", Dil.t("Cevap verdi: %s") % "O süreçler benim değil")
	vg["now"] = 1300.0
	esit("(j) tekrar yok", o.karsilastir(vg, 300000).size(), 0)
	# açılışta zaten 3 dk'yı geçmiş olay turu: olay yok
	o = _yeni(0.0)
	esit("(j) açılışta eski olay turu: olay yok", o.karsilastir(vg, 0).size() + o.karsilastir(vg, 5000).size(), 0)
	# ---- (k) gerçek iki an (anonim fikstür)
	var a := _fikstur("gorev_duz_bitti.jsonl")
	var t0 := float(a["last_active"])
	esit("(k) FF-A: görev turu sayıldı", a["son_tur_kaynak"], "gorev")
	esit("(k) FF-A: arka plan işi kapandı", a["bekleyen_arac"], false)
	esit("(k) FF-A: 1 dk -> yok", Olaylar.bildirim_turu(a, t0 + 60.0), "")
	esit("(k) FF-A: 3 dk -> bitti", Olaylar.bildirim_turu(a, t0 + 200.0), "bitti")
	var a2 := _fikstur("gorev_duz_arka.jsonl")
	esit("(k) FF-A': arka planda test koşarken durdu -> bekleyen iş", a2["bekleyen_arac"], true)
	esit("(k) FF-A': 5 dk -> yok (iş sürüyor)", Olaylar.bildirim_turu(a2, float(a2["last_active"]) + 300.0), "")
	var b := _fikstur("olay_ortuk_soru.jsonl", {"torun_etkin": true})
	esit("(k) FF-B: 'oturum tur bitirdi' olayı (host_synthetic) görev turu", b["son_tur_kaynak"], "gorev")
	esit("(k) FF-B: örtük soru bulundu", b["son_tur_metin_soru"], "C projesinin CLAUDE.md'sine de \"konsol exe yasak\" satırını eklemek gerekiyor; istersen o oturumda söyle, ya da ben ekleyeyim.")
	esit("(k) FF-B: alt oturum çalışsa da 3 dk -> bekliyor", Olaylar.bildirim_turu(b, float(b["last_active"]) + 200.0), "bekliyor")
	var olay_m := "<system-reminder>
The session \"X\" you started (local_1111) finished a turn.
</system-reminder>
<system-reminder>
Linked sessions now
</system-reminder>"
	esit("(k) turnOrigin'siz eski kayıt: yalnız hatırlatmadan oluşan oturum olayı = görev", Okuyucu._gorev_mi(null, olay_m), true)
	esit("(k) turnOrigin host_synthetic = görev", Okuyucu._gorev_mi("host_synthetic", "x"), true)
	esit("(k) turnOrigin human = insan", Okuyucu._gorev_mi("human", "<task-notification>alıntı"), false)
	esit("(k) yalnız 'Linked sessions' hatırlatması (insan metni yok, olay yok) = insan", Okuyucu._gorev_mi(null, "<system-reminder>Linked sessions now</system-reminder>"), false)
	# ---- (l) örtük soru (TR + EN) ve yanlış pozitifler
	for t in ["İstersen o oturumda söyle, ya da ben ekleyeyim.", "Yayına geçmemi ister misin.", "Onaylarsan exe'yi derleyip yayınlarım.",
			"Uygunsa yarın sabah başlayayım.", "Let me know if you want the release notes too.", "I can also add the test; your call.",
			"Testler geçti.

If you'd like, I can push it now.", "Want me to merge the branch."]:
		esit("(l) örtük soru: " + t.substr(0, 30), Okuyucu.metin_sorusu(t) != "", true)
	for t in ["Testler geçti; istersen sonra bakarız diye düşündüm ama gerek kalmadı.", "Kullanıcı isterse ayardan kapatabilir.", "O süreçler benim süreçlerim değil.",
			"Yazdım ve kaydettim.", "Raporu yazdım, sonra derledim.", "The user can let it run overnight.", "Done: tests pass, build is in build/v2.",
			"İstersen yerine 'istenirse' yazdım.", "Bunu söyle(me)k kolay değil, ama bitti."]:
		esit("(l) soru değil: " + t.substr(0, 30), Okuyucu.metin_sorusu(t), "")
	esit("(l) yalnız SON cümleye bakılır", Okuyucu.metin_sorusu("İstersen söyle diye sormuştun. Ekledim ve derledim."), "")

func _init() -> void:
	var ms := 1000   # sahte saat (msec)
	# ---- bildirim_turu (saf kural)
	esit("kural: wrap_up'sız GÖREV ara turu -> yok", Olaylar.bildirim_turu(_m("idle", {"son_tur_kaynak": "gorev"})), "")
	esit("v9.6: insan isteğine düz metin cevap (soru yok) -> bitti", Olaylar.bildirim_turu(_m("idle")), "bitti")
	esit("v9.6: düz cevap, eski plan yarım olsa da -> bitti", Olaylar.bildirim_turu(_m("idle", {"plan_total": 3, "plan_done": 1})), "bitti")
	esit("kural: wrap_up + ask -> bekliyor", Olaylar.bildirim_turu(_m("waiting", {"son_tur_wrapup": true, "son_tur_soru": "Devam?"})), "bekliyor")
	esit("kural: wrap_up, plan tamam, soru yok -> bitti", Olaylar.bildirim_turu(_m("idle", {"son_tur_wrapup": true, "plan_done": 3, "plan_total": 3})), "bitti")
	esit("kural: çalışan işçi varsa yok", Olaylar.bildirim_turu(_m("delegating", {"son_tur_wrapup": true, "workers": [_w("working")]})), "")
	esit("kural: tur bitmediyse yok", Olaylar.bildirim_turu(_m("working", {"son_tur_wrapup": true})), "")
	esit("kural: bekleyen araç varsa yok", Olaylar.bildirim_turu(_m("working", {"tur_bitti": true, "son_tur_wrapup": true, "bekleyen_arac": true})), "")
	esit("(g) plan 1/8 tur bitti soru yok -> bitti YOK", Olaylar.bildirim_turu(_m("idle", {"son_tur_wrapup": true, "plan_done": 1, "plan_total": 8})), "")
	# v9.6: insan turuna düz metinle kapanış artık 'cevap verdi' sayılır (yarım plan engellemez; çalışan işçi/bekleyen araç/20 sn doğrulama hâlâ korur)
	esit("(g) plan 1/8, wrap_up'sız insan turu -> bitti (v9.6)", Olaylar.bildirim_turu(_m("idle", {"plan_done": 1, "plan_total": 8})), "bitti")
	esit("(g) plan 1/8, wrap_up'sız + işçi çalışıyor -> yok", Olaylar.bildirim_turu(_m("delegating", {"plan_done": 1, "plan_total": 8, "workers": [_w("working")]})), "")
	esit("(f) son tool_use sonuçsuz (bekleyen_arac, tur bitmedi) -> yok", Olaylar.bildirim_turu(_m("working", {"tur_bitti": false, "bekleyen_arac": true})), "")
	esit("boşver'li -> yok", Olaylar.bildirim_turu(_m("idle", {"son_tur_wrapup": true, "bosverildi": true})), "")
	# ---- v10.4.1 yanlış "bitti": başlattığı oturum hâlâ çalışıyor / aynı metin / origin'siz teslim turu
	esit("v10.4.1: wrap_up bitti ama alt oturum çalışıyor (torun_etkin) -> yok", Olaylar.bildirim_turu(_m("idle", {"son_tur_wrapup": true, "torun_etkin": true})), "")
	esit("v10.4.1: düz metin insan turu + alt oturum çalışıyor -> yok", Olaylar.bildirim_turu(_m("idle", {"torun_etkin": true})), "")
	esit("v10.4.1: alt oturum çalışıyor ama soru var -> bekliyor", Olaylar.bildirim_turu(_m("waiting", {"son_tur_wrapup": true, "son_tur_soru": "Devam?", "torun_etkin": true})), "bekliyor")
	esit("v10.4.1: origin'siz, <system-reminder> önekli alt ajan teslimi = görev turu", Okuyucu._gorev_mi(null, "<system-reminder>
x
</system-reminder>
Another Claude session sent a message:
<agent-message from=\"a1\">"), true)
	esit("v10.4.1: iki hatırlatma + task-notification = görev turu", Okuyucu._gorev_mi(null, "<system-reminder>a</system-reminder> <system-reminder>b</system-reminder>
<task-notification><task-id>b1</task-id>"), true)
	esit("v10.4.1: hatırlatma + gerçek insan metni = insan", Okuyucu._gorev_mi(null, "<system-reminder>Linked sessions</system-reminder>
Evet, yayınla"), false)
	esit("v10.4.1: origin human her zaman insan", Okuyucu._gorev_mi({"kind": "human"}, "<task-notification>alıntı"), false)
	var od := _yeni(0.0)
	od.karsilastir(_v(_m("working", {"last_active": 100.0})), 0)
	var b1 := _m("idle", {"son_tur_wrapup": true, "recap": "Testler arkada koşuyor.", "last_active": 200.0})
	esit("v10.4.1: ilk bitti bildirilir", _turler(od.karsilastir(_v(b1), 1000)), ["bitti"])
	od.karsilastir(_v(_m("working", {"last_active": 250.0})), 2000)
	var b2 := _m("idle", {"son_tur_wrapup": true, "recap": "Testler arkada koşuyor.", "last_active": 300.0})
	esit("v10.4.1: aynı metinle ikinci bitti bildirilmez", od.karsilastir(_v(b2), 3000).size(), 0)
	var b3 := _m("idle", {"son_tur_wrapup": true, "recap": "Testler bitti, 0 hata.", "last_active": 400.0})
	esit("v10.4.1: yeni metinli bitti bildirilir", _turler(od.karsilastir(_v(b3), 4000)), ["bitti"])
	# ---- (c) son işçi biter, müdür wrap_up + ask ile biter -> "bekliyor" (20 sn doğrulamadan sonra)
	var o := _yeni()
	esit("açılışta olay yok", o.karsilastir(_v(_m("working")), ms).size(), 0)
	var bek := _m("waiting", {"last_active": 110.0, "son_tur_wrapup": true, "son_tur_soru": "v76'ya geçeyim mi?", "soru": "v76'ya geçeyim mi?", "recap": "v75 bitti: boss eklendi. Ayrıntı."})
	esit("(c) koşul sağlanınca hemen olay yok (20 sn bekler)", o.karsilastir(_v(bek), ms + 1000).size(), 0)
	esit("(c) 10 sn sonra hâlâ yok", o.karsilastir(_v(bek), ms + 11000).size(), 0)
	var l := o.karsilastir(_v(bek), ms + 22000)
	esit("(c) 21 sn sonra bekliyor", _turler(l), ["bekliyor"])
	esit("(c) metin: 'Seni bekliyor: <soru>'", l[0]["metin"], Dil.t("Seni bekliyor: %s") % "v76'ya geçeyim mi?")
	esit("(c) şirket", l[0]["kat"], "Sirket A")
	esit("(c) tekrar yok", o.karsilastir(_v(bek), ms + 30000).size(), 0)
	# ---- (d) wrap_up'lı, plan tamam, soru yok -> "bitti"
	o = _yeni()
	o.karsilastir(_v(_m("working")), ms)
	var bit := _m("idle", {"last_active": 120.0, "son_tur_wrapup": true, "plan_done": 3, "plan_total": 3, "recap": "Derlendi ve test edildi. Sıradaki iş yok."})
	o.karsilastir(_v(bit), ms + 1000)
	l = o.karsilastir(_v(bit), ms + 22000)
	esit("(d) bitti", _turler(l), ["bitti"])
	esit("(d) metin: 'İş tamam: <recap ilk cümlesi>'", l[0]["metin"], Dil.t("İş tamam: %s") % "Derlendi ve test edildi")
	# ---- (a) arka planda işçi açıp turu bitiren müdür -> bildirim yok
	o = _yeni()
	o.karsilastir(_v(_m("working")), ms)
	var ara := _m("delegating", {"last_active": 130.0})   # tur bitti, wrap_up yok, işçi çalışıyor
	esit("(a) işçi açıp tur bitti: yok", o.karsilastir(_v(ara, [_w("working")]), ms + 1000).size(), 0)
	esit("(a) 30 sn sonra da yok", o.karsilastir(_v(ara, [_w("working")]), ms + 31000).size(), 0)
	# ---- (b) task-notification turu wrap_up'sız biter -> yok
	var gorev := _m("idle", {"last_active": 900.0, "son_tur_kaynak": "gorev", "son_tur_wrapup": false, "plan_done": 2, "plan_total": 2})   # v10.5.1: 100 sn önce (< 3 dk)
	o.karsilastir(_v(gorev, [_w("done")]), ms + 40000)
	esit("(b) görev ara turu wrap_up'sız: yok", o.karsilastir(_v(gorev, [_w("done")]), ms + 70000).size(), 0)
	# görev turu wrap_up + ask ile biterse bekliyor
	var gorev_ask := _m("waiting", {"last_active": 150.0, "son_tur_kaynak": "gorev", "son_tur_wrapup": true, "son_tur_soru": "Devam edeyim mi?"})
	o.karsilastir(_v(gorev_ask), ms + 71000)
	esit("(b') görev turu wrap_up+ask: bekliyor", _turler(o.karsilastir(_v(gorev_ask), ms + 92000)), ["bekliyor"])
	# ---- (e) 20 sn içinde yeniden çalışma -> iptal
	o = _yeni()
	o.karsilastir(_v(_m("working")), ms)
	var aday := _m("idle", {"last_active": 160.0, "son_tur_wrapup": true, "plan_done": 1, "plan_total": 1, "recap": "Bitti."})
	o.karsilastir(_v(aday), ms + 1000)
	esit("(e) aday bekliyor", o.bekleyen_say(), 1)
	o.karsilastir(_v(_m("working", {"last_active": 165.0})), ms + 9000)   # yeniden çalışmaya başladı
	esit("(e) yeniden çalışma adayı iptal eder", o.bekleyen_say(), 0)
	esit("(e) iptalden sonra olay yok", o.karsilastir(_v(_m("working", {"last_active": 166.0})), ms + 30000).size(), 0)
	# yeni işçi açılırsa da iptal
	o = _yeni()
	o.karsilastir(_v(_m("working")), ms)
	o.karsilastir(_v(aday), ms + 1000)
	o.karsilastir(_v(aday, [_w("working")]), ms + 9000)
	esit("(e') yeni işçi açılınca iptal", o.bekleyen_say(), 0)
	esit("(e') olay yok", o.karsilastir(_v(aday, [_w("working")]), ms + 40000).size(), 0)
	# ---- (f) uzun komut: tur bitmedi, bekleyen araç -> bildirim yok (14 dk sessiz)
	o = _yeni()
	o.karsilastir(_v(_m("working")), ms)
	var uzun := _m("working", {"tur_bitti": false, "bekleyen_arac": true, "last_active": 100.0, "plan_done": 1, "plan_total": 8})
	esit("(f) uzun komut: olay yok", o.karsilastir(_v(uzun), ms + 840000).size(), 0)
	# ---- (g) plan 1/8, tur bitti, soru yok -> bitti yok (wrap_up'lı olsa bile)
	o = _yeni()
	o.karsilastir(_v(_m("working")), ms)
	var g := _m("idle", {"son_tur_wrapup": true, "plan_done": 1, "plan_total": 8, "last_active": 170.0})
	o.karsilastir(_v(g), ms + 1000)
	esit("(g) plan tamamlanmamış: bitti yok", o.karsilastir(_v(g), ms + 60000).size(), 0)
	# ---- doğrulama 0: eski davranış hızı (UI testleri)
	o = _yeni(0.0)
	o.karsilastir(_v(_m("working")), ms)
	esit("doğrulama 0: anında", _turler(o.karsilastir(_v(bek), ms + 10)), ["bekliyor"])
	# ---- açılışta var olan durum olay üretmez
	o = _yeni()
	esit("açılışta bekleyen oturum: olay yok", o.karsilastir(_v(bek), ms).size(), 0)
	esit("açılıştan sonra da yok", o.karsilastir(_v(bek), ms + 60000).size(), 0)
	# ---- işçi olayları aynen
	o = _yeni()
	o.karsilastir(_v(_m("idle"), [_w("working")]), ms)
	l = o.karsilastir(_v(_m("idle"), [_w("done")]), ms + 100)
	esit("isci working->done", _turler(l), ["isci_bitti"])
	esit("isci arac sayisi", l[0]["arac"], 23)
	esit("isci sure", int(l[0]["sure"]), int(700.0 - 400.0))
	o.sifirla()
	o.karsilastir(_v(_m("idle"), [_w("working")]), ms)
	esit("isci working->stale", _turler(o.karsilastir(_v(_m("idle"), [_w("stale")]), ms + 100)), ["takildi"])
	# ---- ornek veri açılışta olay yok
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	o = _yeni()
	esit("ornek veri acilista olay yok", o.karsilastir(d, ms).size(), 0)
	# ---- (h) v7.1: wrap_up HİÇ kullanmayan oturum "?" ile biten metinle durdu -> bekliyor
	var duz := {"wrapup_kullanir": false, "son_tur_metin_soru": "Hangisini seçeyim?", "last_active": 180.0}
	esit("(h) wrap_up'sız oturum + '?' -> bekliyor", Olaylar.bildirim_turu(_m("waiting", duz)), "bekliyor")
	esit("(h) wrap_up KULLANAN oturumun GÖREV ara turu '?' ile bitse de yok", Olaylar.bildirim_turu(_m("idle", {"wrapup_kullanir": true, "son_tur_kaynak": "gorev", "son_tur_metin_soru": "Devam?"})), "")
	esit("v9.6: wrap_up KULLANAN oturumda insan turu düz metin '?' ile bitti -> bekliyor", Olaylar.bildirim_turu(_m("waiting", {"wrapup_kullanir": true, "son_tur_metin_soru": "Başlayayım mı?"})), "bekliyor")
	esit("(h) eski sözlük (son_tur_wrapup yok) -> yok", Olaylar.bildirim_turu({"state": "idle", "tur_bitti": true, "workers": [], "son_tur_kaynak": "insan", "son_tur_metin_soru": "Devam?"}), "")
	esit("(h) '?' yok (görev turu) -> yok", Olaylar.bildirim_turu(_m("idle", {"wrapup_kullanir": false, "son_tur_kaynak": "gorev"})), "")
	var ob := Olaylar.new()
	var bil: Dictionary = ob._bilgi("bitti", _m("idle", {"son_mesaj": "Tamam dostum, böyle kalıyor. Kararı yazdım."}), "Overtime", "m1")
	esit("v9.6: düz cevap metni", bil["metin"], Dil.t("Cevap verdi: %s") % "Tamam dostum, böyle kalıyor")
	esit("(h) işçi çalışırken -> yok", Olaylar.bildirim_turu(_m("delegating", duz.merged({"workers": [_w("working")]}))), "")
	esit("(h) bekleyen araç -> yok", Olaylar.bildirim_turu(_m("working", duz.merged({"bekleyen_arac": true}))), "")
	o = _yeni()
	o.karsilastir(_v(_m("working")), ms)
	o.karsilastir(_v(_m("waiting", duz)), ms + 1000)
	l = o.karsilastir(_v(_m("waiting", duz)), ms + 22000)
	esit("(h) 20 sn sonra bekliyor", _turler(l), ["bekliyor"])
	esit("(h) metin", l[0]["metin"] if l.size() > 0 else "", Dil.t("Seni bekliyor: %s") % "Hangisini seçeyim?")
	_v1051()
	# ---- okuyucu: metin_sorusu ve surum
	esit("metin_sorusu: son cümle", Okuyucu.metin_sorusu("Bitti. Testler geçti.

**Hangisini seçeyim?**"), "Hangisini seçeyim?")
	esit("metin_sorusu: '?' yok", Okuyucu.metin_sorusu("Tamamdır."), "")
	esit("surum: v0 sayılmaz", Okuyucu.surum_bul(["v0 · masa"], ""), "")
	esit("surum: v0 + v3 -> v3", Okuyucu.surum_bul(["v0 ve v3"], ""), "v3")
	esit("surum: başlıkta v0 -> boş", Okuyucu.surum_bul([""], "Bilardo v0"), "")
	# ---- metin
	esit("metin: bekliyor", Olaylar.metin_olustur("bekliyor", "**Devam** mı?", "", ""), Dil.t("Seni bekliyor: %s") % "Devam mı?")
	esit("metin: bitti", Olaylar.metin_olustur("bitti", "", "Test geçti. Sonra rapor.", ""), Dil.t("İş tamam: %s") % "Test geçti")
	# ---- (i) v8 gün sonu özeti kuralları
	var gn := {"tarih": "2026-11-25", "sen_sn": 6480, "ekip_sn": 50040, "gorev_toplam": 44, "calisan_sira": [{"ad": "Geronimo", "tur": "mudur", "sn": 60000}, {"ad": "Max", "tur": "isci", "sn": 30000}, {"ad": "Ada", "tur": "isci", "sn": 1000}]}
	esit("(i) metin", Olaylar.gun_sonu_metni(gn), Dil.t("Günün özeti: ") + Dil.t("sen ≈%s sa, ekip ≈%s sa · %d görev") % ["1.8" if Dil.en_mi() else "1,8", "13.9" if Dil.en_mi() else "13,9", 44] + " · " + Dil.t("en çalışkan: %s") % "Max")
	esit("(i) a: 23:00 sonrası", Olaylar.gun_sonu_karar(gn, 23.2, 0.0, false), "a")
	esit("(i) 22:59'da yok", Olaylar.gun_sonu_karar(gn, 22.9, 0.0, false), "")
	esit("(i) b: 90 dk sessiz + 18:00 sonrası", Olaylar.gun_sonu_karar(gn, 19.0, 5400.0, false), "b")
	esit("(i) b: 89 dk sessiz yok", Olaylar.gun_sonu_karar(gn, 19.0, 5340.0, false), "")
	esit("(i) b: saat 17:59 yok", Olaylar.gun_sonu_karar(gn, 17.9, 9000.0, false), "")
	esit("(i) bildirildiyse yok", Olaylar.gun_sonu_karar(gn, 23.5, 9000.0, true), "")
	esit("(i) ekip < 30 dk yok", Olaylar.gun_sonu_karar({"ekip_sn": 1799}, 23.5, 9000.0, false), "")
	esit("(i) ekip = 30 dk var", Olaylar.gun_sonu_karar({"ekip_sn": 1800}, 23.5, 0.0, false), "a")
	var ge := Olaylar.gun_sonu_olayi(gn, "a", 100.0)
	esit("(i) olay türü", [ge["tur"], ge["gorev"], ge["tarih"]], ["gun_sonu", 44, "2026-11-25"])
	esit("(i) son_etkinlik", Olaylar.son_etkinlik({"floors": [{"managers": [{"last_active": 50.0, "workers": [{"last_active": 70.0}]}]}]}), 70.0)
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)
