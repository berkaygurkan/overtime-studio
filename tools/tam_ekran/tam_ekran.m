// Overtime macOS tam ekran gozcusu (oyun/film profili).
// Kullanim: tam_ekran <durum dosyasi> <ana PID>  |  tam_ekran --oz-test
// YALNIZ OKUR: pencereye yazmaz, klavye/fare dinlemez.
// Dosyaya "<durum> <oturum>" yazar (tam_ekran.cs ile ayni karar makinesi).
#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <unistd.h>

static const double CIKIS_SN = 8.0;
static const double KAPANDI_SN = 1.0;

typedef struct {
	BOOL durum;
	int oturum;
	long long bilinen[64];
	int bilinen_n;
	double uzak_bas;
	long long son_on;
} Karar;

static void karar_init(Karar *k) {
	memset(k, 0, sizeof(*k));
	k->uzak_bas = -1.0;
}

static BOOL bilinen_var(const Karar *k, long long h) {
	for (int i = 0; i < k->bilinen_n; i++) {
		if (k->bilinen[i] == h) return YES;
	}
	return NO;
}

static void bilinen_ekle(Karar *k, long long h) {
	if (h == 0 || bilinen_var(k, h) || k->bilinen_n >= 64) return;
	k->bilinen[k->bilinen_n++] = h;
}

static BOOL karar_adim(Karar *k, long long fg, BOOL tam_ekran, BOOL (*canli)(long long, void *), void *ctx, double t) {
	BOOL eski_d = k->durum;
	int eski_o = k->oturum;

	int j = 0;
	for (int i = 0; i < k->bilinen_n; i++) {
		if (canli(k->bilinen[i], ctx)) {
			k->bilinen[j++] = k->bilinen[i];
		}
	}
	k->bilinen_n = j;

	BOOL oyunda = NO;
	if (fg != 0 && tam_ekran) {
		bilinen_ekle(k, fg);
		oyunda = YES;
	} else if (fg != 0 && bilinen_var(k, fg)) {
		oyunda = YES;
	}

	if (oyunda) {
		if (!k->durum || (fg != k->son_on && k->uzak_bas >= 0.0)) {
			k->oturum++;
		}
		k->durum = YES;
		k->uzak_bas = -1.0;
	} else if (k->durum) {
		if (k->uzak_bas < 0.0) k->uzak_bas = t;
		if (k->bilinen_n == 0 && (t - k->uzak_bas) >= KAPANDI_SN) k->durum = NO;
		else if ((t - k->uzak_bas) >= CIKIS_SN) k->durum = NO;
	}
	k->son_on = fg;
	return (k->durum != eski_d) || (k->oturum != eski_o);
}

static BOOL pid_canli(long long pid, void *ctx) {
	(void)ctx;
	if (pid <= 0) return NO;
	return kill((pid_t)pid, 0) == 0;
}

static BOOL tam_ekran_mi(pid_t pid) {
	if (pid <= 0) return NO;
	NSRunningApplication *app = [NSRunningApplication runningApplicationWithProcessIdentifier:pid];
	if (app == nil) return NO;
	NSString *bid = app.bundleIdentifier ?: @"";
	if ([bid isEqualToString:@"com.apple.finder"] ||
		[bid isEqualToString:@"com.apple.dock"] ||
		[bid isEqualToString:@"com.apple.Spotlight"] ||
		[bid isEqualToString:@"com.apple.notificationcenterui"]) {
		return NO;
	}

	uint32_t disp_count = 0;
	CGDirectDisplayID disps[16];
	CGGetActiveDisplayList(16, disps, &disp_count);

	CFArrayRef win_list = CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID);
	if (!win_list) return NO;

	BOOL menu_bar_visible = NO;
	BOOL app_covers_usable_below_notch = NO;
	BOOL app_covers_full_display = NO;

	NSArray *wins = (__bridge NSArray *)win_list;
	for (NSDictionary *w in wins) {
		NSString *owner = w[(id)kCGWindowOwnerName] ?: @"";
		int layer = [w[(id)kCGWindowLayer] intValue];
		// macOS normal masaustunde Menubar penceresi layer 24 civari olur; tam ekran Space'te gizlenir.
		if ([owner isEqualToString:@"Window Server"] && layer >= 20) {
			CGRect mr = CGRectZero;
			if (CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(id)kCGWindowBounds], &mr)) {
				if (mr.size.height >= 16.0 && mr.size.height <= 64.0 && mr.size.width > 200.0) {
					menu_bar_visible = YES;
				}
			}
		}
		if ([w[(id)kCGWindowOwnerPID] intValue] != (int)pid) continue;
		if (layer != 0) continue;
		double alpha = [w[(id)kCGWindowAlpha] doubleValue];
		if (alpha <= 0.0) continue;

		CGRect wb = CGRectZero;
		if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(id)kCGWindowBounds], &wb)) continue;

		for (uint32_t i = 0; i < disp_count; i++) {
			CGRect db = CGDisplayBounds(disps[i]);
			if (wb.size.width >= db.size.width - 2.0 && fabs(wb.origin.x - db.origin.x) <= 2.0) {
				if (wb.size.height >= db.size.height - 2.0 && fabs(wb.origin.y - db.origin.y) <= 2.0) {
					app_covers_full_display = YES;
				} else if (wb.size.height >= db.size.height - 64.0 && wb.origin.y <= db.origin.y + 64.0) {
					app_covers_usable_below_notch = YES;
				}
			}
		}
	}
	CFRelease(win_list);

	if (app_covers_full_display) return YES;
	if (app_covers_usable_below_notch && !menu_bar_visible) return YES;
	return NO;
}

static long long on_plan(pid_t kendi_pid) {
	NSRunningApplication *front = [[NSWorkspace sharedWorkspace] frontmostApplication];
	if (front == nil) return 0;
	pid_t p = front.processIdentifier;
	if (p == kendi_pid) return 0;
	return (long long)p;
}

static void yaz(const char *yol, const Karar *k) {
	FILE *f = fopen(yol, "w");
	if (!f) return;
	fprintf(f, "%s %d", k->durum ? "1" : "0", k->oturum);
	fclose(f);
}

// ---------------------------------------------------------------- oz test
typedef struct { long long ids[8]; int n; } TestCanli;
static BOOL test_canli(long long h, void *ctx) {
	TestCanli *tc = (TestCanli *)ctx;
	for (int i = 0; i < tc->n; i++) {
		if (tc->ids[i] == h) return YES;
	}
	return NO;
}

static int g_hata = 0;
static void esit_i(const char *ad, int a, int b) {
	BOOL ok = (a == b);
	if (!ok) g_hata++;
	printf("  %s %s%s\n", ok ? "ok" : "X", ad, ok ? "" : " (HATA)");
}

static int oz_test(void) {
	TestCanli tc = { .ids = {100, 200, 300}, .n = 3 };
	Karar k;
	karar_init(&k);
	karar_adim(&k, 200, NO, test_canli, &tc, 0.0); esit_i("masaustu -> 0", k.durum, NO);
	karar_adim(&k, 100, YES, test_canli, &tc, 1.0); esit_i("oyun tam ekran -> 1", k.durum, YES); esit_i("oturum 1", k.oturum, 1);
	karar_adim(&k, 200, NO, test_canli, &tc, 2.0); esit_i("alt-tab tarayici 1 sn -> hala 1", k.durum, YES);
	karar_adim(&k, 100, NO, test_canli, &tc, 3.0); esit_i("oyuna donus -> 1 (bilinen oyun)", k.durum, YES); esit_i("donus yeni oturum", k.oturum, 2);
	karar_adim(&k, 100, NO, test_canli, &tc, 3.5); esit_i("ayni oturum", k.oturum, 2);
	double t = 4.0;
	for (int i = 0; i < 20; i++) {
		karar_adim(&k, (i % 2 == 0) ? 200 : 100, NO, test_canli, &tc, t);
		t += 0.3;
	}
	esit_i("hizli alt-tab spam -> hep 1", k.durum, YES);
	karar_adim(&k, 200, NO, test_canli, &tc, 20.0);
	karar_adim(&k, 200, NO, test_canli, &tc, 27.9); esit_i("7,9 sn uzak -> 1", k.durum, YES);
	karar_adim(&k, 200, NO, test_canli, &tc, 28.1); esit_i("8 sn uzak -> 0", k.durum, NO);
	karar_adim(&k, 100, NO, test_canli, &tc, 40.0); esit_i("bilinen oyun yeniden on plana -> aninda 1", k.durum, YES);
	tc.ids[0] = 0;
	karar_adim(&k, 200, NO, test_canli, &tc, 41.0);
	karar_adim(&k, 200, NO, test_canli, &tc, 42.1); esit_i("oyun kapandi -> 1 sn'de 0", k.durum, NO);
	karar_adim(&k, 0, NO, test_canli, &tc, 43.0); esit_i("on plan yok (Overtime) -> 0 kalir", k.durum, NO);
	Karar k2;
	karar_init(&k2);
	karar_adim(&k2, 300, YES, test_canli, &tc, 0.0);
	karar_adim(&k2, 0, NO, test_canli, &tc, 1.0); esit_i("Overtime tik uzaklasma sayilir ama 8 sn", k2.durum, YES);
	printf("%s\n", g_hata == 0 ? "SONUC: TAMAM" : "SONUC: HATA");
	return g_hata == 0 ? 0 : 1;
}

int main(int argc, const char **argv) {
	@autoreleasepool {
		if (argc >= 2 && strcmp(argv[1], "--oz-test") == 0) {
			return oz_test();
		}
		if (argc < 3) return 2;
		const char *yol = argv[1];
		pid_t kendi_pid = (pid_t)atoi(argv[2]);
		if (kendi_pid <= 0) return 2;

		Karar k;
		karar_init(&k);
		NSDate *t0 = [NSDate date];
		id obs = [[[NSWorkspace sharedWorkspace] notificationCenter]
			addObserverForName:NSWorkspaceDidActivateApplicationNotification
			object:nil
			queue:[NSOperationQueue mainQueue]
			usingBlock:^(NSNotification *note) {
				(void)note;
				CFRunLoopStop(CFRunLoopGetMain());
			}];

		long long fg0 = on_plan(kendi_pid);
		karar_adim(&k, fg0, fg0 != 0 && tam_ekran_mi((pid_t)fg0), pid_canli, NULL, 0.0);
		yaz(yol, &k);

		while (kill(kendi_pid, 0) == 0) {
			@autoreleasepool {
				[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
				long long fg = on_plan(kendi_pid);
				// Bilinen PID için karar_adim zaten oyun oturumunu sürdürür.
				BOOL tam = fg != 0 && !bilinen_var(&k, fg) && tam_ekran_mi((pid_t)fg);
				double elapsed = -[t0 timeIntervalSinceNow];
				if (karar_adim(&k, fg, tam, pid_canli, NULL, elapsed)) {
					yaz(yol, &k);
				}
			}
		}
		[[[NSWorkspace sharedWorkspace] notificationCenter] removeObserver:obs];
	}
	return 0;
}
