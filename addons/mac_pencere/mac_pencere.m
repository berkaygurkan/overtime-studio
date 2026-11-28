// Overtime macOS pencere / Dock / erisilebilirlik GDExtension yardimcisi.
// Pure C + Objective-C (AppKit, ApplicationServices): harici bagimlilik yok.
#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "gdextension_interface.h"

static GDExtensionClassLibraryPtr g_lib = NULL;
static GDExtensionInterfaceStringNameNewWithUtf8Chars g_sn_new = NULL;
static GDExtensionInterfaceStringNewWithUtf8Chars g_str_new = NULL;
static GDExtensionInterfaceStringToUtf8Chars g_str_to_utf8 = NULL;
static GDExtensionInterfaceVariantGetPtrDestructor g_get_dtor = NULL;
static GDExtensionInterfaceGetVariantFromTypeConstructor g_from_var = NULL;
static GDExtensionInterfaceGetVariantToTypeConstructor g_to_var = NULL;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 g_reg_class = NULL;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod g_reg_method = NULL;
static GDExtensionInterfaceClassdbConstructObject3 g_construct_obj = NULL;
static GDExtensionInterfaceObjectSetInstance g_set_inst = NULL;

typedef uint64_t gd_sn_t;
typedef uint8_t gd_str_t[8];

static gd_sn_t sn_make(const char *s) {
	gd_sn_t sn = 0;
	g_sn_new(&sn, s);
	return sn;
}

static void sn_free(gd_sn_t *sn) {
	GDExtensionPtrDestructor d = g_get_dtor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	if (d && sn) {
		d(sn);
	}
}

static void str_make(gd_str_t *st, const char *s) {
	memset(st, 0, sizeof(*st));
	g_str_new(st, s);
}

static void str_free(gd_str_t *st) {
	GDExtensionPtrDestructor d = g_get_dtor(GDEXTENSION_VARIANT_TYPE_STRING);
	if (d && st) {
		d(st);
	}
}

static NSString *gd_str_to_nsstring(GDExtensionConstStringPtr sp) {
	if (!g_str_to_utf8 || !sp) {
		return @"";
	}
	GDExtensionInt len = g_str_to_utf8(sp, NULL, 0);
	if (len <= 0) {
		return @"";
	}
	char *buf = (char *)malloc((size_t)len + 1);
	if (!buf) {
		return @"";
	}
	g_str_to_utf8(sp, buf, len);
	buf[len] = '\0';
	NSString *res = [NSString stringWithUTF8String:buf];
	free(buf);
	return res ? res : @"";
}

static NSString *var_to_nsstring(GDExtensionConstVariantPtr v) {
	if (!g_to_var || !g_str_to_utf8 || !v) {
		return @"";
	}
	GDExtensionTypeFromVariantConstructorFunc to_str = g_to_var(GDEXTENSION_VARIANT_TYPE_STRING);
	gd_str_t st;
	memset(&st, 0, sizeof(st));
	to_str(&st, (GDExtensionVariantPtr)v);
	NSString *res = gd_str_to_nsstring(&st);
	str_free(&st);
	return res;
}

static GDExtensionObjectPtr mp_create(void *p_userdata, GDExtensionBool p_notify_postinitialize) {
	(void)p_userdata;
	(void)p_notify_postinitialize;
	gd_sn_t parent = sn_make("Object");
	gd_sn_t cls = sn_make("MacPencere");
	GDExtensionObjectPtr obj = g_construct_obj(&parent);
	void *inst = malloc(sizeof(int));
	g_set_inst(obj, &cls, inst);
	sn_free(&parent);
	sn_free(&cls);
	return obj;
}

static void mp_free(void *p_userdata, GDExtensionClassInstancePtr p_instance) {
	(void)p_userdata;
	free(p_instance);
}

static void dock_gizle_impl(GDExtensionBool gizle) {
	dispatch_block_t blk = ^{
		if (NSApp == nil) {
			return;
		}
		NSApplicationActivationPolicy policy = gizle
			? NSApplicationActivationPolicyAccessory
			: NSApplicationActivationPolicyRegular;
		if ([NSApp activationPolicy] != policy) {
			[NSApp setActivationPolicy:policy];
		}
	};
	if ([NSThread isMainThread]) {
		blk();
	} else {
		dispatch_sync(dispatch_get_main_queue(), blk);
	}
}

static BOOL g_masaustu_modu = NO;
static NSWindow *g_ana_win = nil;

static BOOL ana_plaza_penceresi_mi(NSWindow *win) {
	if (!win) {
		return NO;
	}
	if (NSClassFromString(@"OvertimeAdaWindow") && [win isKindOfClass:NSClassFromString(@"OvertimeAdaWindow")]) {
		return NO;
	}
	if (win == g_ana_win) {
		return YES;
	}
	NSRect f = [win frame];
	if (f.size.width >= 200.0 && f.size.height >= 200.0) {
		g_ana_win = win;
		return YES;
	}
	return NO;
}

static void pencere_gizle_impl(GDExtensionBool gizle) {
	dispatch_block_t blk = ^{
		if (NSApp == nil) {
			return;
		}
		NSWindow *hedef = g_ana_win;
		if (!hedef) {
			for (NSWindow *win in [NSApp windows]) {
				if (ana_plaza_penceresi_mi(win)) {
					hedef = win;
					break;
				}
			}
		}
		if (!hedef) {
			return;
		}
		if (gizle) {
			[hedef setAlphaValue:0.0];
			[hedef orderOut:nil];
		} else {
			[hedef setAlphaValue:1.0];
			[hedef orderFrontRegardless];
		}
	};
	if ([NSThread isMainThread]) {
		blk();
	} else {
		dispatch_sync(dispatch_get_main_queue(), blk);
	}
}

static void masaustu_uygula_win(NSWindow *win, BOOL etkin) {
	if (!ana_plaza_penceresi_mi(win)) {
		return;
	}
	NSWindowCollectionBehavior cb = [win collectionBehavior];
	cb &= ~NSWindowCollectionBehaviorFullScreenAuxiliary;
	if (etkin) {
		NSInteger lvl = (NSInteger)CGWindowLevelForKey(kCGDesktopIconWindowLevelKey);
		[win setLevel:lvl];
		cb |= NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle;
		[win setCollectionBehavior:cb];
	} else {
		cb &= ~NSWindowCollectionBehaviorIgnoresCycle;
		[win setCollectionBehavior:cb];
		if ([win level] == (NSInteger)CGWindowLevelForKey(kCGDesktopIconWindowLevelKey)) {
			[win setLevel:NSNormalWindowLevel];
		}
	}
}

static void masaustu_modu_impl(GDExtensionBool etkin) {
	dispatch_block_t blk = ^{
		g_masaustu_modu = etkin ? YES : NO;
		if (NSApp == nil) {
			return;
		}
		for (NSWindow *win in [NSApp windows]) {
			if (!ana_plaza_penceresi_mi(win)) {
				continue;
			}
			masaustu_uygula_win(win, g_masaustu_modu);
			if ([win isVisible]) {
				[win orderFrontRegardless];
			}
		}
	};
	if ([NSThread isMainThread]) {
		blk();
	} else {
		dispatch_sync(dispatch_get_main_queue(), blk);
	}
}

static void pencere_temizle_impl(GDExtensionBool tum_masaustuler) {
	dispatch_block_t blk = ^{
		if (NSApp == nil) {
			return;
		}
		for (NSWindow *win in [NSApp windows]) {
			if (([win styleMask] & NSWindowStyleMaskBorderless) && ![win isOpaque]) {
				[win setHasShadow:NO];
			}
			NSWindowCollectionBehavior cb = [win collectionBehavior];
			cb &= ~NSWindowCollectionBehaviorFullScreenAuxiliary;
			if (tum_masaustuler || g_masaustu_modu) {
				cb |= NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary;
			} else {
				cb &= ~NSWindowCollectionBehaviorCanJoinAllSpaces;
			}
			[win setCollectionBehavior:cb];
			if (g_masaustu_modu) {
				masaustu_uygula_win(win, YES);
			}
		}
	};
	if ([NSThread isMainThread]) {
		blk();
	} else {
		dispatch_sync(dispatch_get_main_queue(), blk);
	}
}

// YALNIZ kullanici plazayi acikca sectiginde (_one_getir) cagrilir; veri turu/olaylardan asla cagrilmaz.
static void one_getir_impl(void) {
	const char *ot = getenv("OFIS_TEST");
	if (ot != NULL && strcmp(ot, "1") == 0) {
		return;
	}
	dispatch_block_t blk = ^{
		if (NSApp == nil) {
			return;
		}
		if (g_ana_win) {
			[g_ana_win setAlphaValue:1.0];
		}
		if (g_masaustu_modu) {
			for (NSWindow *win in [NSApp windows]) {
				if (ana_plaza_penceresi_mi(win) && [win isVisible]) {
					[win setAlphaValue:1.0];
					masaustu_uygula_win(win, YES);
					[win orderFrontRegardless];
				}
			}
			return;
		}
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
		[NSApp activateIgnoringOtherApps:YES];
#pragma clang diagnostic pop
		for (NSWindow *win in [NSApp windows]) {
			if (![win isVisible] && win != g_ana_win) {
				continue;
			}
			if ([win frame].size.width < 64.0 && win != g_ana_win) {
				continue;
			}
			[win setAlphaValue:1.0];
			[win orderFrontRegardless];
			[win makeKeyAndOrderFront:nil];
		}
	};
	if ([NSThread isMainThread]) {
		blk();
	} else {
		dispatch_sync(dispatch_get_main_queue(), blk);
	}
}

static _Atomic int g_ada_tiklandi = 0;
static _Atomic int g_ada_uyari_bitti = 0;

@interface OvertimeAdaWindow : NSWindow
@end

@implementation OvertimeAdaWindow
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

@interface OvertimeAdaView : NSView
@property (nonatomic, copy) NSString *durumMetin;
@property (nonatomic, copy) NSString *acMetin;
@property (nonatomic, assign) BOOL bekliyor;
@property (nonatomic, assign) BOOL hovered;
@property (nonatomic, assign) BOOL peeking;
@property (nonatomic, assign) BOOL retracting;
@property (nonatomic, assign) BOOL standbyEnabled;
@property (nonatomic, assign) BOOL alertActive;
@property (nonatomic, copy) NSString *alertTitle;
@property (nonatomic, copy) NSString *alertDetail;
@property (nonatomic, copy) NSString *alertKind;
@property (nonatomic, assign) NSTimeInterval alertRemaining;
@property (nonatomic, assign) CFTimeInterval alertStartedAt;
@property (nonatomic, assign) BOOL hasNotch;
@property (nonatomic, assign) CGFloat notchH;
@property (nonatomic, assign) CGFloat notchW;
@property (nonatomic, assign) CGFloat targetLipH;
@property (nonatomic, assign) CGFloat targetLipW;
@property (nonatomic, assign) NSUInteger animGen;
@property (nonatomic, retain) NSTrackingArea *trackArea;
@property (nonatomic, assign) NSTimer *peekTimer;
@property (nonatomic, assign) NSTimer *alertTimer;
@property (nonatomic, retain) CALayer *bridgeLayer;
@property (nonatomic, retain) CALayer *pillLayer;
@property (nonatomic, retain) CALayer *dotHaloLayer;
@property (nonatomic, retain) CALayer *dotLayer;
@property (nonatomic, retain) CATextLayer *statusLabel;
@property (nonatomic, retain) CALayer *badgeLayer;
@property (nonatomic, retain) CATextLayer *badgeGlyph;
@property (nonatomic, retain) CATextLayer *alertTitleLabel;
@property (nonatomic, retain) CATextLayer *alertDetailLabel;
@property (nonatomic, retain) CALayer *progressTrackLayer;
@property (nonatomic, retain) CALayer *progressFillLayer;
@property (nonatomic, retain) CALayer *actionPillLayer;
@property (nonatomic, retain) CATextLayer *actionLabel;
@property (nonatomic, retain) CATextLayer *compactIconLabel;
@property (nonatomic, retain) CATextLayer *wingCountLabel;
@property (nonatomic, assign) NSTimer *hoverWatchTimer;
- (void)guncelleDurum:(NSString *)metin ac:(NSString *)ac bekl:(BOOL)bekl anim:(BOOL)anim;
- (void)gosterUyari:(NSString *)baslik alt:(NSString *)alt tur:(NSString *)tur ac:(NSString *)ac sure:(NSTimeInterval)sure;
- (void)gizleAnim;
- (void)stopAnim;
@end

@implementation OvertimeAdaView

- (instancetype)initWithFrame:(NSRect)frameRect {
	self = [super initWithFrame:frameRect];
	if (self) {
		[self setupLayers];
	}
	return self;
}

- (void)dealloc {
	[self stopAnim];
	if (self.peekTimer) { [self.peekTimer invalidate]; self.peekTimer = nil; }
	if (self.alertTimer) { [self.alertTimer invalidate]; self.alertTimer = nil; }
	if (self.hoverWatchTimer) { [self.hoverWatchTimer invalidate]; self.hoverWatchTimer = nil; }
	if (self.trackArea) { [self removeTrackingArea:self.trackArea]; [self.trackArea release]; self.trackArea = nil; }
	[_bridgeLayer release];
	[_pillLayer release];
	[_dotHaloLayer release];
	[_dotLayer release];
	[_statusLabel release];
	[_badgeLayer release];
	[_badgeGlyph release];
	[_alertTitleLabel release];
	[_alertDetailLabel release];
	[_progressTrackLayer release];
	[_progressFillLayer release];
	[_actionPillLayer release];
	[_actionLabel release];
	[_compactIconLabel release];
	[_wingCountLabel release];
	[_durumMetin release];
	[_acMetin release];
	[_alertTitle release];
	[_alertDetail release];
	[_alertKind release];
	[super dealloc];
}

- (BOOL)isOpaque { return NO; }

- (CGFloat)currentScale {
	if (self.window && self.window.screen) {
		return self.window.screen.backingScaleFactor;
	}
	NSScreen *main = [NSScreen mainScreen];
	return main ? main.backingScaleFactor : 2.0;
}

- (void)setupLayers {
	CALayer *root = [CALayer layer];
	root.masksToBounds = YES;
	[self setLayer:root];
	[self setWantsLayer:YES];

	CALayer *pill = [CALayer layer];
	pill.anchorPoint = CGPointMake(0.5, 1.0);
	pill.masksToBounds = YES;
	if (@available(macOS 10.13, *)) {
		pill.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
	}
	pill.backgroundColor = [[NSColor blackColor] CGColor];
	pill.borderWidth = 1.0;
	pill.borderColor = [[NSColor colorWithCalibratedWhite:1.0 alpha:0.16] CGColor];
	pill.opacity = 0.0;
	[root addSublayer:pill];
	self.pillLayer = pill;

	CALayer *bridge = [CALayer layer];
	bridge.backgroundColor = [[NSColor blackColor] CGColor];
	bridge.anchorPoint = CGPointMake(0.5, 1.0);
	bridge.opacity = 0.0;
	[root addSublayer:bridge];
	self.bridgeLayer = bridge;

	CALayer *halo = [CALayer layer];
	halo.bounds = CGRectMake(0, 0, 12.0, 12.0);
	halo.cornerRadius = 6.0;
	[pill addSublayer:halo];
	self.dotHaloLayer = halo;

	CALayer *dot = [CALayer layer];
	dot.bounds = CGRectMake(0, 0, 6.4, 6.4);
	dot.cornerRadius = 3.2;
	[pill addSublayer:dot];
	self.dotLayer = dot;

	CATextLayer *status = [CATextLayer layer];
	NSFont *statusFont = [NSFont systemFontOfSize:11.5 weight:NSFontWeightMedium];
	status.font = (CFTypeRef)statusFont;
	status.fontSize = statusFont.pointSize;
	status.foregroundColor = [[NSColor colorWithCalibratedWhite:1.0 alpha:0.95] CGColor];
	status.truncationMode = kCATruncationEnd;
	status.alignmentMode = kCAAlignmentLeft;
	status.wrapped = NO;
	[pill addSublayer:status];
	self.statusLabel = status;

	CALayer *badge = [CALayer layer];
	badge.bounds = CGRectMake(0, 0, 22.0, 22.0);
	badge.cornerRadius = 11.0;
	badge.borderWidth = 1.0;
	badge.opacity = 0.0;
	[pill addSublayer:badge];
	self.badgeLayer = badge;

	CATextLayer *glyph = [CATextLayer layer];
	NSFont *glyphFont = [NSFont systemFontOfSize:11.5 weight:NSFontWeightBold];
	glyph.font = (CFTypeRef)glyphFont;
	glyph.fontSize = glyphFont.pointSize;
	glyph.alignmentMode = kCAAlignmentCenter;
	glyph.wrapped = NO;
	glyph.bounds = CGRectMake(0, 0, 22.0, 15.0);
	glyph.position = CGPointMake(11.0, 11.0);
	[badge addSublayer:glyph];
	self.badgeGlyph = glyph;

	CATextLayer *aTitle = [CATextLayer layer];
	NSFont *titleFont = [NSFont systemFontOfSize:11.5 weight:NSFontWeightSemibold];
	aTitle.font = (CFTypeRef)titleFont;
	aTitle.fontSize = titleFont.pointSize;
	aTitle.foregroundColor = [[NSColor colorWithCalibratedWhite:1.0 alpha:0.97] CGColor];
	aTitle.truncationMode = kCATruncationEnd;
	aTitle.alignmentMode = kCAAlignmentLeft;
	aTitle.wrapped = NO;
	aTitle.opacity = 0.0;
	[pill addSublayer:aTitle];
	self.alertTitleLabel = aTitle;

	CATextLayer *aDetail = [CATextLayer layer];
	NSFont *detFont = [NSFont systemFontOfSize:10.5 weight:NSFontWeightRegular];
	aDetail.font = (CFTypeRef)detFont;
	aDetail.fontSize = detFont.pointSize;
	aDetail.foregroundColor = [[NSColor colorWithCalibratedWhite:1.0 alpha:0.74] CGColor];
	aDetail.truncationMode = kCATruncationEnd;
	aDetail.alignmentMode = kCAAlignmentLeft;
	aDetail.wrapped = NO;
	aDetail.opacity = 0.0;
	[pill addSublayer:aDetail];
	self.alertDetailLabel = aDetail;

	CALayer *pTrack = [CALayer layer];
	pTrack.backgroundColor = [[NSColor colorWithCalibratedWhite:1.0 alpha:0.10] CGColor];
	pTrack.cornerRadius = 1.0;
	pTrack.opacity = 0.0;
	[pill addSublayer:pTrack];
	self.progressTrackLayer = pTrack;

	CALayer *pFill = [CALayer layer];
	pFill.anchorPoint = CGPointMake(0.0, 0.5);
	pFill.cornerRadius = 1.0;
	[pTrack addSublayer:pFill];
	self.progressFillLayer = pFill;

	CALayer *actPill = [CALayer layer];
	actPill.masksToBounds = YES;
	actPill.opacity = 0.0;
	[pill addSublayer:actPill];
	self.actionPillLayer = actPill;

	CATextLayer *actLbl = [CATextLayer layer];
	NSFont *btnFont = [NSFont systemFontOfSize:11.0 weight:NSFontWeightSemibold];
	actLbl.font = (CFTypeRef)btnFont;
	actLbl.fontSize = btnFont.pointSize;
	actLbl.foregroundColor = [[NSColor colorWithCalibratedRed:1.0 green:0.84 blue:0.35 alpha:1.0] CGColor];
	actLbl.alignmentMode = kCAAlignmentCenter;
	actLbl.wrapped = NO;
	[actPill addSublayer:actLbl];
	self.actionLabel = actLbl;

	CATextLayer *ico = [CATextLayer layer];
	ico.font = (CFTypeRef)btnFont;
	ico.fontSize = btnFont.pointSize;
	ico.string = @"⌂";
	ico.foregroundColor = [[NSColor colorWithCalibratedRed:1.0 green:0.84 blue:0.35 alpha:0.90] CGColor];
	ico.alignmentMode = kCAAlignmentCenter;
	ico.wrapped = NO;
	ico.bounds = CGRectMake(0, 0, 16.0, 16.0);
	[pill addSublayer:ico];
	self.compactIconLabel = ico;

	CATextLayer *wingCnt = [CATextLayer layer];
	NSFont *wingFont = [NSFont monospacedDigitSystemFontOfSize:11.0 weight:NSFontWeightSemibold];
	wingCnt.font = (CFTypeRef)wingFont;
	wingCnt.fontSize = wingFont.pointSize;
	wingCnt.foregroundColor = [[NSColor colorWithCalibratedWhite:1.0 alpha:0.92] CGColor];
	wingCnt.alignmentMode = kCAAlignmentLeft;
	wingCnt.wrapped = NO;
	wingCnt.bounds = CGRectMake(0, 0, 20.0, 15.0);
	wingCnt.opacity = 0.0;
	[pill addSublayer:wingCnt];
	self.wingCountLabel = wingCnt;

	[self syncScales];
}

- (void)syncScales {
	CGFloat s = [self currentScale];
	if (self.layer) self.layer.contentsScale = s;
	if (self.bridgeLayer) self.bridgeLayer.contentsScale = s;
	if (self.pillLayer) self.pillLayer.contentsScale = s;
	if (self.statusLabel) self.statusLabel.contentsScale = s;
	if (self.badgeGlyph) self.badgeGlyph.contentsScale = s;
	if (self.alertTitleLabel) self.alertTitleLabel.contentsScale = s;
	if (self.alertDetailLabel) self.alertDetailLabel.contentsScale = s;
	if (self.actionLabel) self.actionLabel.contentsScale = s;
	if (self.compactIconLabel) self.compactIconLabel.contentsScale = s;
	if (self.wingCountLabel) self.wingCountLabel.contentsScale = s;
}

- (void)viewDidMoveToWindow {
	[super viewDidMoveToWindow];
	[self syncScales];
}

- (void)setFrameSize:(NSSize)newSize {
	[super setFrameSize:newSize];
	[self applyLayoutAnimated:NO];
}

- (CGFloat)collapsedW { return self.hasNotch ? fmax(self.notchW, 178.0) : 210.0; }
- (CGFloat)expandedW  { return self.hasNotch ? fmax(self.notchW + 96.0, 290.0) : 296.0; }
- (CGFloat)alertW     { return self.hasNotch ? fmax(self.notchW + 178.0, 372.0) : 372.0; }

- (NSColor *)colorForAlertKind:(NSString *)tur {
	if ([tur isEqualToString:@"bilgi"]) {
		return [NSColor colorWithCalibratedRed:0.15 green:0.78 blue:0.95 alpha:1.0];
	}
	if ([tur isEqualToString:@"bitti"]) {
		return [NSColor colorWithCalibratedRed:0.24 green:0.82 blue:0.56 alpha:1.0];
	}
	if ([tur isEqualToString:@"isci_bitti"]) {
		return [NSColor colorWithCalibratedRed:0.56 green:0.90 blue:0.69 alpha:1.0];
	}
	if ([tur isEqualToString:@"takildi"]) {
		return [NSColor colorWithCalibratedRed:1.00 green:0.55 blue:0.26 alpha:1.0];
	}
	if ([tur isEqualToString:@"gun_sonu"] || [tur isEqualToString:@"rekor"]) {
		return [NSColor colorWithCalibratedRed:0.68 green:0.54 blue:0.98 alpha:1.0];
	}
	return [NSColor colorWithCalibratedRed:0.96 green:0.74 blue:0.24 alpha:1.0];
}

- (NSString *)glyphForAlertKind:(NSString *)tur {
	if ([tur isEqualToString:@"bilgi"]) return @"●";
	if ([tur isEqualToString:@"bitti"] || [tur isEqualToString:@"isci_bitti"]) return @"✓";
	if ([tur isEqualToString:@"gun_sonu"] || [tur isEqualToString:@"rekor"]) return @"★";
	return @"!";
}

- (CASpringAnimation *)makeSpringRetracting:(BOOL)retract {
	CASpringAnimation *sp = [CASpringAnimation animation];
	sp.mass = retract ? 0.62 : 0.72;
	sp.stiffness = retract ? 540.0 : 420.0;
	sp.damping = retract ? 32.0 : 21.0;
	sp.initialVelocity = 0.0;
	sp.duration = fmax(retract ? 0.22 : 0.34, sp.settlingDuration);
	return sp;
}

- (void)animLayer:(CALayer *)layer keyPath:(NSString *)kp toValue:(id)val template:(CASpringAnimation *)tmpl animated:(BOOL)anim {
	if (!layer || !val) return;
	CALayer *pres = anim ? ([layer presentationLayer] ?: layer) : layer;
	id fromVal = [pres valueForKeyPath:kp];
	[layer setValue:val forKeyPath:kp];
	if (!anim || !tmpl) {
		[layer removeAnimationForKey:kp];
		return;
	}
	if (fromVal && [fromVal isEqual:val]) {
		[layer removeAnimationForKey:kp];
		return;
	}
	CASpringAnimation *a = [[tmpl copy] autorelease];
	a.keyPath = kp;
	a.fromValue = fromVal ?: val;
	a.toValue = val;
	a.removedOnCompletion = YES;
	[layer addAnimation:a forKey:kp];
}

- (void)snapHiddenBehindNotch {
	NSRect b = self.bounds;
	CGFloat midX = b.size.width * 0.5;
	CGFloat seamY = b.size.height - (self.hasNotch ? self.notchH : 0.0);
	CGFloat startW = fmax(self.notchW, 178.0);

	[CATransaction begin];
	[CATransaction setDisableActions:YES];
	[self.pillLayer removeAllAnimations];
	[self.bridgeLayer removeAllAnimations];
	[self.dotLayer removeAllAnimations];
	[self.dotHaloLayer removeAllAnimations];
	[self.statusLabel removeAllAnimations];
	[self.badgeLayer removeAllAnimations];
	[self.alertTitleLabel removeAllAnimations];
	[self.alertDetailLabel removeAllAnimations];
	[self.progressTrackLayer removeAllAnimations];
	[self.progressFillLayer removeAllAnimations];
	[self.actionPillLayer removeAllAnimations];
	[self.compactIconLabel removeAllAnimations];
	[self.wingCountLabel removeAllAnimations];

	self.pillLayer.position = CGPointMake(midX, seamY);
	self.pillLayer.bounds = CGRectMake(0, 0, startW, 0.0);
	self.pillLayer.cornerRadius = 0.0;
	self.pillLayer.opacity = 0.0;

	self.bridgeLayer.position = CGPointMake(midX, seamY + 5.0);
	self.bridgeLayer.bounds = CGRectMake(0, 0, startW - 2.0, 7.0);
	self.bridgeLayer.opacity = 0.0;
	[CATransaction commit];
	[CATransaction flush];
}

- (CGFloat)currentAlertTrackWidth {
	NSRect b = self.bounds;
	CGFloat w = fmin([self alertW], fmax(160.0, b.size.width - 4.0));
	return fmax(40.0, w - 28.0);
}

- (void)startProgressAnimationDuration:(NSTimeInterval)dur fromFraction:(CGFloat)frac {
	if (!self.progressFillLayer || dur <= 0.02) return;
	CGFloat trackW = [self currentAlertTrackWidth];
	CGFloat startW = trackW * fmax(0.0, fmin(1.0, frac));
	[CATransaction begin];
	[CATransaction setDisableActions:YES];
	[self.progressFillLayer removeAnimationForKey:@"progressShrink"];
	self.progressFillLayer.position = CGPointMake(0.0, 1.0);
	self.progressFillLayer.bounds = CGRectMake(0, 0, 0.0, 2.0);
	CABasicAnimation *anim = [CABasicAnimation animationWithKeyPath:@"bounds"];
	anim.fromValue = [NSValue valueWithRect:NSMakeRect(0, 0, startW, 2.0)];
	anim.toValue = [NSValue valueWithRect:NSMakeRect(0, 0, 0.0, 2.0)];
	anim.duration = dur;
	anim.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear];
	anim.removedOnCompletion = YES;
	[self.progressFillLayer addAnimation:anim forKey:@"progressShrink"];
	[CATransaction commit];
}

- (void)pauseAlertCountdownIfHovered {
	if (!self.alertActive || !self.alertTimer) return;
	CFTimeInterval elapsed = CACurrentMediaTime() - self.alertStartedAt;
	self.alertRemaining = fmax(0.9, self.alertRemaining - elapsed);
	[self.alertTimer invalidate];
	self.alertTimer = nil;

	CALayer *pres = [self.progressFillLayer presentationLayer] ?: self.progressFillLayer;
	CGFloat curW = pres.bounds.size.width;
	[CATransaction begin];
	[CATransaction setDisableActions:YES];
	[self.progressFillLayer removeAnimationForKey:@"progressShrink"];
	self.progressFillLayer.bounds = CGRectMake(0, 0, curW, 2.0);
	[CATransaction commit];
}

- (void)resumeAlertCountdown {
	if (!self.alertActive) return;
	if (self.alertTimer) {
		[self.alertTimer invalidate];
		self.alertTimer = nil;
	}
	NSTimeInterval rem = fmax(0.9, self.alertRemaining);
	self.alertRemaining = rem;
	self.alertStartedAt = CACurrentMediaTime();
	self.alertTimer = [NSTimer scheduledTimerWithTimeInterval:rem
	                                                   target:self
	                                                 selector:@selector(endAlert:)
	                                                 userInfo:nil
	                                                  repeats:NO];
	[[NSRunLoop mainRunLoop] addTimer:self.alertTimer forMode:NSRunLoopCommonModes];

	CGFloat trackW = [self currentAlertTrackWidth];
	CGFloat curW = self.progressFillLayer.bounds.size.width;
	CGFloat frac = (trackW > 1.0 && curW > 0.5) ? (curW / trackW) : 1.0;
	[self startProgressAnimationDuration:rem fromFraction:frac];
}

- (void)updateDotPulse:(BOOL)active hovered:(BOOL)hov {
	if (!self.dotHaloLayer) return;
	if (!active) {
		[self.dotHaloLayer removeAnimationForKey:@"haloPulse"];
		return;
	}
	if (![self.dotHaloLayer animationForKey:@"haloPulse"]) {
		CABasicAnimation *sc = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
		sc.fromValue = @(1.0);
		sc.toValue = @(hov ? 1.75 : 1.45);
		sc.duration = hov ? 0.65 : 1.15;
		sc.autoreverses = YES;
		sc.repeatCount = HUGE_VALF;
		sc.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
		[self.dotHaloLayer addAnimation:sc forKey:@"haloPulse"];
	}
}

- (void)applyLayoutAnimated:(BOOL)anim {
	if (!self.pillLayer) return;
	[self syncScales];

	BOOL alertMode = (!self.retracting && self.alertActive);
	BOOL expanded = (!self.retracting && !alertMode && (self.hovered || self.peeking));

	CGFloat lipH = self.retracting ? 0.0 : (alertMode ? 54.0 : (expanded ? 36.0 : 22.0));
	CGFloat lipW = self.retracting ? fmax(self.notchW, 178.0) : (alertMode ? [self alertW] : (expanded ? [self expandedW] : [self collapsedW]));
	self.targetLipH = lipH;
	self.targetLipW = lipW;

	NSRect b = self.bounds;
	CGFloat midX = b.size.width * 0.5;
	CGFloat seamY = b.size.height - (self.hasNotch ? self.notchH : 0.0);
	CGFloat w = fmin(lipW, fmax(160.0, b.size.width - 4.0));
	CGFloat rBot = self.retracting ? 4.0 : (alertMode ? 20.0 : (expanded ? 14.0 : 12.0));

	if (@available(macOS 10.13, *)) {
		BOOL widerThanNotch = (self.hasNotch && w > self.notchW + 2.0);
		self.pillLayer.maskedCorners = widerThanNotch
			? (kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner | kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner)
			: (kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner);
	}

	NSUInteger gen = ++self.animGen;
	BOOL retractNow = self.retracting;

	CASpringAnimation *sp = anim ? [self makeSpringRetracting:retractNow] : nil;

	[CATransaction begin];
	[CATransaction setDisableActions:YES];
	if (retractNow) {
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.26 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
			if (self.retracting && self.animGen == gen && !self.standbyEnabled && self.window) {
				[self.window orderOut:nil];
			}
		});
	}

	NSColor *alertCol = [self colorForAlertKind:(self.alertKind ?: @"bekliyor")];
	NSColor *rim = alertMode
		? [alertCol colorWithAlphaComponent:(self.hovered ? 0.95 : 0.78)]
		: (self.hovered
			? [NSColor colorWithCalibratedRed:1.0 green:0.82 blue:0.29 alpha:0.88]
			: (self.bekliyor
				? [NSColor colorWithCalibratedRed:1.0 green:0.82 blue:0.29 alpha:0.55]
				: [NSColor colorWithCalibratedWhite:1.0 alpha:0.16]));
	self.pillLayer.borderColor = [rim CGColor];
	self.pillLayer.borderWidth = alertMode ? 1.25 : 1.0;

	NSColor *dotCol = self.bekliyor
		? [NSColor colorWithCalibratedRed:1.0 green:0.82 blue:0.29 alpha:1.0]
		: [NSColor colorWithCalibratedRed:0.27 green:0.78 blue:0.47 alpha:1.0];
	self.dotHaloLayer.backgroundColor = [[dotCol colorWithAlphaComponent:0.32] CGColor];
	self.dotLayer.backgroundColor = [dotCol CGColor];

	CGFloat bridgeW = fmin(w, self.notchW) - 2.0;
	self.bridgeLayer.position = CGPointMake(midX, seamY + 5.0);
	self.bridgeLayer.bounds = CGRectMake(0, 0, fmax(bridgeW, 10.0), 6.5);
	CGFloat bridgeOp = (self.hasNotch && !retractNow) ? 1.0 : 0.0;
	[self animLayer:self.bridgeLayer keyPath:@"opacity" toValue:@(bridgeOp) template:sp animated:anim];

	[self animLayer:self.pillLayer keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(midX, seamY)] template:sp animated:anim];
	[self animLayer:self.pillLayer keyPath:@"bounds" toValue:[NSValue valueWithRect:NSMakeRect(0, 0, w, lipH)] template:sp animated:anim];
	[self animLayer:self.pillLayer keyPath:@"cornerRadius" toValue:@(rBot) template:sp animated:anim];
	[self animLayer:self.pillLayer keyPath:@"opacity" toValue:@(retractNow ? 0.0 : 1.0) template:sp animated:anim];

	CGFloat contentScale = retractNow ? 0.84 : 1.0;
	[self animLayer:self.badgeLayer keyPath:@"transform.scale" toValue:@(contentScale) template:sp animated:anim];
	[self animLayer:self.alertTitleLabel keyPath:@"transform.scale" toValue:@(contentScale) template:sp animated:anim];
	[self animLayer:self.alertDetailLabel keyPath:@"transform.scale" toValue:@(contentScale) template:sp animated:anim];
	[self animLayer:self.actionPillLayer keyPath:@"transform.scale" toValue:@(contentScale) template:sp animated:anim];

	CGFloat contentH = fmax(lipH, 16.0);
	CGFloat midY = contentH * 0.5;
	CGFloat dotX = 14.0;
	CGFloat steadyOp = (!retractNow && !alertMode) ? 1.0 : 0.0;
	CGFloat alertOp = (!retractNow && alertMode) ? 1.0 : 0.0;

	[self animLayer:self.dotHaloLayer keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(dotX, midY)] template:sp animated:anim];
	[self animLayer:self.dotHaloLayer keyPath:@"opacity" toValue:@(steadyOp) template:sp animated:anim];
	[self animLayer:self.dotLayer keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(dotX, midY)] template:sp animated:anim];
	[self animLayer:self.dotLayer keyPath:@"opacity" toValue:@(steadyOp) template:sp animated:anim];
	[self updateDotPulse:(!retractNow && !alertMode) hovered:self.hovered];
	self.wingCountLabel.opacity = 0.0;

	NSString *acText = self.acMetin ?: @"Plazayı aç";
	NSString *btnText = [NSString stringWithFormat:@"⌂ %@", acText];
	NSFont *btnFont = [NSFont systemFontOfSize:11.0 weight:NSFontWeightSemibold];
	NSSize bsz = [btnText sizeWithAttributes:@{NSFontAttributeName: btnFont}];
	CGFloat pw = ceil(bsz.width) + 14.0;
	CGFloat ph = fmin(22.0, fmax(16.0, contentH - 10.0));

	NSColor *pillBg = alertMode
		? [alertCol colorWithAlphaComponent:(self.hovered ? 0.28 : 0.16)]
		: (self.hovered
			? [NSColor colorWithCalibratedRed:1.0 green:0.82 blue:0.29 alpha:0.26]
			: [NSColor colorWithCalibratedRed:1.0 green:0.82 blue:0.29 alpha:0.14]);
	NSColor *btnTextCol = alertMode ? alertCol : [NSColor colorWithCalibratedRed:1.0 green:0.84 blue:0.35 alpha:1.0];
	self.actionPillLayer.backgroundColor = [pillBg CGColor];
	self.actionPillLayer.cornerRadius = ph * 0.5;
	self.actionLabel.foregroundColor = [btnTextCol CGColor];
	self.actionLabel.string = btnText;
	CGFloat lblH = ceil(bsz.height);
	self.actionLabel.bounds = CGRectMake(0, 0, pw, lblH);
	self.actionLabel.position = CGPointMake(pw * 0.5, ph * 0.5);

	BOOL showActionPill = (!retractNow && (expanded || alertMode));
	CGFloat actionY = alertMode ? (midY + 2.0) : midY;
	[self animLayer:self.actionPillLayer keyPath:@"bounds" toValue:[NSValue valueWithRect:NSMakeRect(0, 0, pw, ph)] template:sp animated:anim];
	[self animLayer:self.actionPillLayer keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(w - 10.0 - pw * 0.5, actionY)] template:sp animated:anim];
	[self animLayer:self.actionPillLayer keyPath:@"opacity" toValue:@(showActionPill ? 1.0 : 0.0) template:sp animated:anim];

	[self animLayer:self.compactIconLabel keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(w - 13.0, midY)] template:sp animated:anim];
	[self animLayer:self.compactIconLabel keyPath:@"opacity" toValue:@((!retractNow && !expanded && !alertMode) ? 0.90 : 0.0) template:sp animated:anim];

	NSString *txt = (self.durumMetin && self.durumMetin.length > 0)
		? [NSString stringWithFormat:@"Overtime · %@", self.durumMetin]
		: @"Overtime";
	NSFont *statusFont = [NSFont systemFontOfSize:11.0 weight:NSFontWeightMedium];
	self.statusLabel.font = (CFTypeRef)statusFont;
	self.statusLabel.fontSize = statusFont.pointSize;
	NSSize tsz = [txt sizeWithAttributes:@{NSFontAttributeName: statusFont}];
	CGFloat rightReserve = expanded ? (18.0 + pw) : 24.0;
	CGFloat textX = dotX + 9.0;
	CGFloat maxTextW = fmax(20.0, w - rightReserve - textX - 4.0);
	CGFloat statusH = ceil(tsz.height);
	self.statusLabel.string = txt;

	[self animLayer:self.statusLabel keyPath:@"bounds" toValue:[NSValue valueWithRect:NSMakeRect(0, 0, maxTextW, statusH)] template:sp animated:anim];
	[self animLayer:self.statusLabel keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(textX + maxTextW * 0.5, midY)] template:sp animated:anim];
	[self animLayer:self.statusLabel keyPath:@"opacity" toValue:@(steadyOp) template:sp animated:anim];

	self.badgeLayer.backgroundColor = [[alertCol colorWithAlphaComponent:0.20] CGColor];
	self.badgeLayer.borderColor = [[alertCol colorWithAlphaComponent:0.75] CGColor];
	self.badgeGlyph.foregroundColor = [alertCol CGColor];
	self.badgeGlyph.string = [self glyphForAlertKind:(self.alertKind ?: @"bekliyor")];
	CGFloat badgeX = 24.0;
	CGFloat badgeY = midY + 2.0;
	[self animLayer:self.badgeLayer keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(badgeX, badgeY)] template:sp animated:anim];
	[self animLayer:self.badgeLayer keyPath:@"opacity" toValue:@(alertOp) template:sp animated:anim];

	CGFloat alertTextX = 42.0;
	CGFloat alertRightReserve = 20.0 + pw;
	CGFloat alertTextW = fmax(40.0, w - alertRightReserve - alertTextX - 4.0);

	NSString *aTitleStr = (self.alertTitle && self.alertTitle.length > 0) ? self.alertTitle : @"Overtime";
	NSFont *titleFont = [NSFont systemFontOfSize:11.5 weight:NSFontWeightSemibold];
	NSSize atsz = [aTitleStr sizeWithAttributes:@{NSFontAttributeName: titleFont}];
	self.alertTitleLabel.string = aTitleStr;
	CGFloat titleH = ceil(atsz.height);
	BOOL hasDet = (self.alertDetail && self.alertDetail.length > 0);
	CGFloat titleY = hasDet ? (midY + 9.0) : (midY + 2.0);
	[self animLayer:self.alertTitleLabel keyPath:@"bounds" toValue:[NSValue valueWithRect:NSMakeRect(0, 0, alertTextW, titleH)] template:sp animated:anim];
	[self animLayer:self.alertTitleLabel keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(alertTextX + alertTextW * 0.5, titleY)] template:sp animated:anim];
	[self animLayer:self.alertTitleLabel keyPath:@"opacity" toValue:@(alertOp) template:sp animated:anim];

	NSString *aDetStr = self.alertDetail ?: @"";
	NSFont *detFont = [NSFont systemFontOfSize:10.5 weight:NSFontWeightRegular];
	NSSize adsz = [aDetStr sizeWithAttributes:@{NSFontAttributeName: detFont}];
	self.alertDetailLabel.string = aDetStr;
	CGFloat detH = fmax(12.0, ceil(adsz.height));
	[self animLayer:self.alertDetailLabel keyPath:@"bounds" toValue:[NSValue valueWithRect:NSMakeRect(0, 0, alertTextW, detH)] template:sp animated:anim];
	[self animLayer:self.alertDetailLabel keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(alertTextX + alertTextW * 0.5, midY - 6.0)] template:sp animated:anim];
	[self animLayer:self.alertDetailLabel keyPath:@"opacity" toValue:@((alertMode && !retractNow && hasDet) ? 1.0 : 0.0) template:sp animated:anim];

	CGFloat trackW = fmax(40.0, w - 28.0);
	self.progressFillLayer.backgroundColor = [[alertCol colorWithAlphaComponent:0.85] CGColor];
	[self animLayer:self.progressTrackLayer keyPath:@"bounds" toValue:[NSValue valueWithRect:NSMakeRect(0, 0, trackW, 2.0)] template:sp animated:anim];
	[self animLayer:self.progressTrackLayer keyPath:@"position" toValue:[NSValue valueWithPoint:NSMakePoint(w * 0.5, 5.0)] template:sp animated:anim];
	[self animLayer:self.progressTrackLayer keyPath:@"opacity" toValue:@(alertOp) template:sp animated:anim];

	[CATransaction commit];
}

- (void)stopAnim {
	if (self.peekTimer) {
		[self.peekTimer invalidate];
		self.peekTimer = nil;
	}
	if (self.alertTimer) {
		[self.alertTimer invalidate];
		self.alertTimer = nil;
	}
	if (self.hoverWatchTimer) {
		[self.hoverWatchTimer invalidate];
		self.hoverWatchTimer = nil;
	}
	if (self.progressFillLayer) {
		[self.progressFillLayer removeAllAnimations];
	}
	if (self.dotHaloLayer) {
		[self.dotHaloLayer removeAllAnimations];
	}
	if (self.pillLayer) {
		[self.pillLayer removeAllAnimations];
	}
}

- (void)schedulePeekEnd {
	if (self.peekTimer) {
		[self.peekTimer invalidate];
		self.peekTimer = nil;
	}
	self.peeking = YES;
	self.peekTimer = [NSTimer scheduledTimerWithTimeInterval:1.45
	                                                  target:self
	                                                selector:@selector(endPeek:)
	                                                userInfo:nil
	                                                 repeats:NO];
	[[NSRunLoop mainRunLoop] addTimer:self.peekTimer forMode:NSRunLoopCommonModes];
}

- (void)endPeek:(NSTimer *)t {
	(void)t;
	self.peekTimer = nil;
	self.peeking = NO;
	if (!self.retracting && !self.alertActive && !self.hovered) {
		if (self.standbyEnabled) {
			self.retracting = YES;
		}
		[self applyLayoutAnimated:YES];
	}
}

- (void)endAlert:(NSTimer *)t {
	(void)t;
	self.alertTimer = nil;
	self.alertActive = NO;
	self.alertRemaining = 0.0;
	atomic_store(&g_ada_uyari_bitti, 1);
	if (!self.retracting) {
		if (self.standbyEnabled && !self.hovered) {
			self.retracting = YES;
		}
		[self applyLayoutAnimated:YES];
	}
}

- (void)guncelleDurum:(NSString *)metin ac:(NSString *)ac bekl:(BOOL)bekl anim:(BOOL)anim {
	BOOL wasHidden = (!self.window || ![self.window isVisible]);
	NSString *nextMetin = metin ?: @"";
	NSString *nextAc = ac ?: @"Plazayı aç";
	BOOL textChanged = ![nextMetin isEqualToString:(self.durumMetin ?: @"")] || ![nextAc isEqualToString:(self.acMetin ?: @"")] || (self.bekliyor != bekl);

	self.durumMetin = nextMetin;
	self.acMetin = nextAc;
	self.bekliyor = bekl;
	self.standbyEnabled = YES;
	[self startHoverWatch];

	if (self.alertActive) {
		return;
	}

	if (self.hovered) {
		self.retracting = NO;
		if (textChanged || anim) {
			[self applyLayoutAnimated:anim];
		}
		return;
	}

	if (anim) {
		self.retracting = NO;
		if (wasHidden || self.targetLipH < 1.0) {
			[self snapHiddenBehindNotch];
			if (self.window) {
				[self.window orderFrontRegardless];
			}
		}
		[self schedulePeekEnd];
		[self applyLayoutAnimated:YES];
		return;
	}

	self.retracting = YES;
	if (wasHidden) {
		[self snapHiddenBehindNotch];
		if (self.window) {
			[self.window orderFrontRegardless];
		}
	}
}

- (void)gosterUyari:(NSString *)baslik alt:(NSString *)alt tur:(NSString *)tur ac:(NSString *)ac sure:(NSTimeInterval)sure {
	BOOL wasHidden = (!self.window || ![self.window isVisible] || self.retracting || self.targetLipH < 1.0);
	if (self.peekTimer) {
		[self.peekTimer invalidate];
		self.peekTimer = nil;
	}
	if (self.alertTimer) {
		[self.alertTimer invalidate];
		self.alertTimer = nil;
	}
	self.standbyEnabled = YES;
	[self startHoverWatch];
	self.peeking = NO;
	self.retracting = NO;
	self.alertActive = YES;
	self.alertTitle = baslik ?: @"Overtime";
	self.alertDetail = alt ?: @"";
	self.alertKind = tur ?: @"bekliyor";
	if (ac && ac.length > 0) {
		self.acMetin = ac;
	}
	atomic_store(&g_ada_uyari_bitti, 0);

	NSTimeInterval dur = fmax(1.2, fmin(10.0, sure > 0.0 ? sure : 3.6));
	self.alertRemaining = dur;
	self.alertStartedAt = CACurrentMediaTime();

	if (wasHidden) {
		[self snapHiddenBehindNotch];
		if (self.window) {
			[self.window orderFrontRegardless];
		}
	}
	[self applyLayoutAnimated:YES];
	if (self.badgeLayer) {
		CAKeyframeAnimation *pop = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
		pop.values = @[@(0.55), @(1.18), @(0.95), @(1.0)];
		pop.keyTimes = @[@(0.0), @(0.45), @(0.75), @(1.0)];
		pop.duration = 0.44;
		pop.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
		[self.badgeLayer addAnimation:pop forKey:@"badgePop"];
	}
	if (self.hovered) {
		CGFloat trackW = [self currentAlertTrackWidth];
		[CATransaction begin];
		[CATransaction setDisableActions:YES];
		[self.progressFillLayer removeAnimationForKey:@"progressShrink"];
		self.progressFillLayer.position = CGPointMake(0.0, 1.0);
		self.progressFillLayer.bounds = CGRectMake(0, 0, trackW, 2.0);
		[CATransaction commit];
	} else {
		self.alertTimer = [NSTimer scheduledTimerWithTimeInterval:dur
		                                                   target:self
		                                                 selector:@selector(endAlert:)
		                                                 userInfo:nil
		                                                  repeats:NO];
		[[NSRunLoop mainRunLoop] addTimer:self.alertTimer forMode:NSRunLoopCommonModes];
		[self startProgressAnimationDuration:dur fromFraction:1.0];
	}
}

- (void)gizleAnim {
	if (self.peekTimer) {
		[self.peekTimer invalidate];
		self.peekTimer = nil;
	}
	if (self.alertTimer) {
		[self.alertTimer invalidate];
		self.alertTimer = nil;
	}
	if (!self.standbyEnabled) {
		[self stopHoverWatch];
	}
	self.peeking = NO;
	self.alertActive = NO;
	self.hovered = NO;
	if (self.retracting || !self.window || ![self.window isVisible]) return;
	self.retracting = YES;
	[self applyLayoutAnimated:YES];
}

- (void)updateTrackingAreas {
	[super updateTrackingAreas];
	if (self.trackArea) {
		[self removeTrackingArea:self.trackArea];
		[self.trackArea release];
		self.trackArea = nil;
	}
	NSTrackingAreaOptions opts = NSTrackingMouseEnteredAndExited | NSTrackingMouseMoved | NSTrackingActiveAlways | NSTrackingInVisibleRect;
	self.trackArea = [[NSTrackingArea alloc] initWithRect:self.bounds options:opts owner:self userInfo:nil];
	[self addTrackingArea:self.trackArea];
}

- (void)startHoverWatch {
	if (self.hoverWatchTimer) return;
	self.hoverWatchTimer = [NSTimer scheduledTimerWithTimeInterval:0.12
	                                                        target:self
	                                                      selector:@selector(checkHoverBounds:)
	                                                      userInfo:nil
	                                                       repeats:YES];
	[[NSRunLoop mainRunLoop] addTimer:self.hoverWatchTimer forMode:NSRunLoopCommonModes];
}

- (void)stopHoverWatch {
	if (self.hoverWatchTimer) {
		[self.hoverWatchTimer invalidate];
		self.hoverWatchTimer = nil;
	}
}

- (void)checkHoverBounds:(NSTimer *)t {
	(void)t;
	if (!self.window || ![self.window isVisible] || (!self.standbyEnabled && !self.hovered && !self.alertActive)) {
		[self stopHoverWatch];
		return;
	}
	NSPoint screenPt = [NSEvent mouseLocation];
	NSPoint winPt = [self.window convertPointFromScreen:screenPt];
	NSPoint localPt = [self convertPoint:winPt fromView:nil];
	BOOL inside = [self pointInPill:localPt];
	if (inside && !self.hovered) {
		if (!self.alertActive && !self.standbyEnabled) return;
		self.hovered = YES;
		self.retracting = NO;
		[[NSCursor pointingHandCursor] set];
		if (self.alertActive) [self pauseAlertCountdownIfHovered];
		[self applyLayoutAnimated:YES];
	} else if (!inside && self.hovered) {
		self.hovered = NO;
		[[NSCursor arrowCursor] set];
		if (self.alertActive) {
			[self resumeAlertCountdown];
			if (!self.retracting) [self applyLayoutAnimated:YES];
		} else if (self.standbyEnabled) {
			self.retracting = YES;
			[self applyLayoutAnimated:YES];
		} else {
			[self stopHoverWatch];
			if (!self.retracting) [self applyLayoutAnimated:YES];
		}
	}
}

- (BOOL)pointInPill:(NSPoint)pt {
	NSRect b = self.bounds;
	CGFloat midX = b.size.width * 0.5;
	if (self.retracting || self.targetLipH < 2.0) {
		if (!self.standbyEnabled) return NO;
		if (self.hasNotch) {
			CGFloat nw = fmax(self.notchW, 160.0);
			return (pt.x >= midX - nw * 0.5 && pt.x <= midX + nw * 0.5 &&
			        pt.y >= b.size.height - self.notchH - 2.0 && pt.y <= b.size.height);
		}
		return (pt.x >= midX - 64.0 && pt.x <= midX + 64.0 &&
		        pt.y >= b.size.height - 8.0 && pt.y <= b.size.height);
	}
	CALayer *src = self.pillLayer ? ([self.pillLayer presentationLayer] ?: self.pillLayer) : nil;
	NSRect pf = src ? NSRectFromCGRect(src.frame) : NSZeroRect;
	if (pf.size.height < 2.0) {
		CGFloat seamY = b.size.height - (self.hasNotch ? self.notchH : 0.0);
		pf = NSMakeRect(midX - self.targetLipW * 0.5, seamY - self.targetLipH, self.targetLipW, self.targetLipH);
	}
	return (pt.x >= NSMinX(pf) - 8.0 && pt.x <= NSMaxX(pf) + 8.0 &&
	        pt.y >= NSMinY(pf) - 6.0 && pt.y <= b.size.height);
}

- (NSView *)hitTest:(NSPoint)point {
	NSPoint local = [self convertPoint:point fromView:self.superview];
	return [self pointInPill:local] ? self : nil;
}

- (void)mouseEntered:(NSEvent *)event {
	NSPoint pt = [self convertPoint:[event locationInWindow] fromView:nil];
	if (![self pointInPill:pt]) return;
	if (!self.hovered) {
		self.hovered = YES;
		self.retracting = NO;
		[[NSCursor pointingHandCursor] set];
		[self startHoverWatch];
		if (self.alertActive) [self pauseAlertCountdownIfHovered];
		[self applyLayoutAnimated:YES];
	}
}

- (void)mouseMoved:(NSEvent *)event {
	NSPoint pt = [self convertPoint:[event locationInWindow] fromView:nil];
	BOOL nowH = [self pointInPill:pt];
	if (nowH != self.hovered) {
		self.hovered = nowH;
		if (nowH) {
			self.retracting = NO;
			[[NSCursor pointingHandCursor] set];
			[self startHoverWatch];
			if (self.alertActive) [self pauseAlertCountdownIfHovered];
			[self applyLayoutAnimated:YES];
		} else {
			[[NSCursor arrowCursor] set];
			if (self.alertActive) {
				[self resumeAlertCountdown];
				if (!self.retracting) [self applyLayoutAnimated:YES];
			} else if (self.standbyEnabled) {
				self.retracting = YES;
				[self applyLayoutAnimated:YES];
			} else {
				[self stopHoverWatch];
				if (!self.retracting) [self applyLayoutAnimated:YES];
			}
		}
	}
}

- (void)mouseExited:(NSEvent *)event {
	(void)event;
	if (self.hovered) {
		self.hovered = NO;
		[[NSCursor arrowCursor] set];
		if (self.alertActive) {
			[self resumeAlertCountdown];
			if (!self.retracting) [self applyLayoutAnimated:YES];
		} else if (self.standbyEnabled) {
			self.retracting = YES;
			[self applyLayoutAnimated:YES];
		} else {
			[self stopHoverWatch];
			if (!self.retracting) [self applyLayoutAnimated:YES];
		}
	}
}

- (void)mouseDown:(NSEvent *)event {
	(void)event;
	self.standbyEnabled = NO;
	[self stopHoverWatch];
	atomic_store(&g_ada_tiklandi, 1);
	[self gizleAnim];
}

@end

static OvertimeAdaWindow *g_ada_win = nil;
static OvertimeAdaView *g_ada_view = nil;

static void ada_konumla(void) {
	if (!g_ada_win || !g_ada_view) return;
	NSArray<NSScreen *> *screens = [NSScreen screens];
	NSScreen *scr = (screens && screens.count > 0) ? [screens objectAtIndex:0] : [NSScreen mainScreen];
	if (!scr) return;
	NSRect f = scr.frame;
	BOOL hasNotch = NO;
	CGFloat notchH = 0.0;
	CGFloat notchW = 186.0;
	CGFloat centerX = NSMidX(f);
	if (@available(macOS 12.0, *)) {
		NSEdgeInsets sa = scr.safeAreaInsets;
		NSRect tl = scr.auxiliaryTopLeftArea;
		NSRect tr = scr.auxiliaryTopRightArea;
		if (sa.top > 0.0 && tl.size.width > 0.0 && tr.size.width > 0.0 && NSMinX(tr) > NSMaxX(tl)) {
			hasNotch = YES;
			notchH = sa.top;
			notchW = NSMinX(tr) - NSMaxX(tl);
			centerX = (NSMaxX(tl) + NSMinX(tr)) * 0.5;
		}
	}
	CGFloat winW = fmax(notchW + 220.0, 408.0);
	CGFloat winH = notchH + 72.0;
	NSRect wr = NSMakeRect(round(centerX - winW * 0.5), NSMaxY(f) - winH, winW, winH);
	g_ada_view.hasNotch = hasNotch;
	g_ada_view.notchH = notchH;
	g_ada_view.notchW = notchW;
	if (!NSEqualRects(g_ada_win.frame, wr)) {
		[g_ada_win setFrame:wr display:NO];
		[g_ada_view setFrame:NSMakeRect(0, 0, winW, winH)];
	}
}

static void ensure_ada_window(void) {
	if (g_ada_win) return;
	g_ada_win = [[OvertimeAdaWindow alloc] initWithContentRect:NSMakeRect(0, 0, 392, 94)
	                                                 styleMask:NSWindowStyleMaskBorderless
	                                                   backing:NSBackingStoreBuffered
	                                                     defer:NO];
	[g_ada_win setOpaque:NO];
	[g_ada_win setBackgroundColor:[NSColor clearColor]];
	[g_ada_win setHasShadow:NO];
	[g_ada_win setLevel:NSStatusWindowLevel + 1];
	[g_ada_win setIgnoresMouseEvents:NO];
	[g_ada_win setAcceptsMouseMovedEvents:YES];
	[g_ada_win setCollectionBehavior:NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle];
	g_ada_view = [[OvertimeAdaView alloc] initWithFrame:NSMakeRect(0, 0, 392, 94)];
	[g_ada_win setContentView:g_ada_view];
}

static void ada_goster_impl(NSString *metin, NSString *ac_metin, GDExtensionBool bekliyor, GDExtensionBool animasyon) {
	NSString *mCopy = [[metin ?: @"" copy] autorelease];
	NSString *aCopy = [[ac_metin ?: @"" copy] autorelease];
	dispatch_block_t blk = ^{
		@autoreleasepool {
			if (NSApp == nil) return;
			ensure_ada_window();
			ada_konumla();
			[g_ada_view guncelleDurum:mCopy ac:aCopy bekl:(bekliyor != 0) anim:(animasyon != 0)];
			[g_ada_win orderFrontRegardless];
		}
	};
	if ([NSThread isMainThread]) {
		blk();
	} else {
		dispatch_sync(dispatch_get_main_queue(), blk);
	}
}

static void ada_uyari_goster_impl(NSString *baslik, NSString *alt, NSString *tur, NSString *ac_metin, double sure) {
	NSString *bCopy = [[baslik ?: @"" copy] autorelease];
	NSString *lCopy = [[alt ?: @"" copy] autorelease];
	NSString *tCopy = [[tur ?: @"" copy] autorelease];
	NSString *aCopy = [[ac_metin ?: @"" copy] autorelease];
	dispatch_block_t blk = ^{
		@autoreleasepool {
			if (NSApp == nil) return;
			ensure_ada_window();
			ada_konumla();
			[g_ada_view gosterUyari:bCopy alt:lCopy tur:tCopy ac:aCopy sure:sure];
			[g_ada_win orderFrontRegardless];
		}
	};
	if ([NSThread isMainThread]) {
		blk();
	} else {
		dispatch_sync(dispatch_get_main_queue(), blk);
	}
}

static void ada_gizle_impl(void) {
	dispatch_block_t blk = ^{
		@autoreleasepool {
			if (g_ada_view) {
				g_ada_view.standbyEnabled = NO;
				if (g_ada_win && [g_ada_win isVisible]) {
					[g_ada_view gizleAnim];
				} else {
					[g_ada_view stopHoverWatch];
				}
			}
			atomic_store(&g_ada_uyari_bitti, 0);
		}
	};
	if ([NSThread isMainThread]) {
		blk();
	} else {
		dispatch_sync(dispatch_get_main_queue(), blk);
	}
}

static void call_dock_gizle(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)ret;
	if (argc < 1) {
		if (err) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; err->argument = 0; err->expected = 1; }
		return;
	}
	GDExtensionTypeFromVariantConstructorFunc to_bool = g_to_var(GDEXTENSION_VARIANT_TYPE_BOOL);
	GDExtensionBool b = 0;
	to_bool(&b, (GDExtensionVariantPtr)args[0]);
	dock_gizle_impl(b);
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_dock_gizle(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)ret;
	GDExtensionBool b = *(const GDExtensionBool *)args[0];
	dock_gizle_impl(b);
}

static void call_pencere_temizle(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)ret;
	if (argc < 1) {
		if (err) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; err->argument = 0; err->expected = 1; }
		return;
	}
	GDExtensionTypeFromVariantConstructorFunc to_bool = g_to_var(GDEXTENSION_VARIANT_TYPE_BOOL);
	GDExtensionBool b = 0;
	to_bool(&b, (GDExtensionVariantPtr)args[0]);
	pencere_temizle_impl(b);
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_pencere_temizle(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)ret;
	GDExtensionBool b = *(const GDExtensionBool *)args[0];
	pencere_temizle_impl(b);
}

static void call_erisim_var_mi(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)args; (void)argc;
	GDExtensionBool ok = AXIsProcessTrusted() ? 1 : 0;
	if (ret) {
		GDExtensionVariantFromTypeConstructorFunc from_bool = g_from_var(GDEXTENSION_VARIANT_TYPE_BOOL);
		from_bool(ret, &ok);
	}
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_erisim_var_mi(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)args;
	if (ret) {
		*(GDExtensionBool *)ret = AXIsProcessTrusted() ? 1 : 0;
	}
}

static void call_one_getir(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)args; (void)argc; (void)ret;
	one_getir_impl();
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_one_getir(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)args; (void)ret;
	one_getir_impl();
}

static void call_masaustu_modu(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)ret;
	if (argc < 1) {
		if (err) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; err->argument = 0; err->expected = 1; }
		return;
	}
	GDExtensionTypeFromVariantConstructorFunc to_bool = g_to_var(GDEXTENSION_VARIANT_TYPE_BOOL);
	GDExtensionBool b = 0;
	to_bool(&b, (GDExtensionVariantPtr)args[0]);
	masaustu_modu_impl(b);
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_masaustu_modu(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)ret;
	GDExtensionBool b = *(const GDExtensionBool *)args[0];
	masaustu_modu_impl(b);
}

static void call_pencere_gizle(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)ret;
	if (argc < 1) {
		if (err) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; err->argument = 0; err->expected = 1; }
		return;
	}
	GDExtensionTypeFromVariantConstructorFunc to_bool = g_to_var(GDEXTENSION_VARIANT_TYPE_BOOL);
	GDExtensionBool b = 0;
	to_bool(&b, (GDExtensionVariantPtr)args[0]);
	pencere_gizle_impl(b);
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_pencere_gizle(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)ret;
	GDExtensionBool b = *(const GDExtensionBool *)args[0];
	pencere_gizle_impl(b);
}

static void call_ada_goster(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)ret;
	if (argc < 4) {
		if (err) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; err->argument = (int32_t)argc; err->expected = 4; }
		return;
	}
	NSString *metin = var_to_nsstring(args[0]);
	NSString *ac_metin = var_to_nsstring(args[1]);
	GDExtensionTypeFromVariantConstructorFunc to_bool = g_to_var(GDEXTENSION_VARIANT_TYPE_BOOL);
	GDExtensionBool bekliyor = 0;
	GDExtensionBool animasyon = 0;
	to_bool(&bekliyor, (GDExtensionVariantPtr)args[2]);
	to_bool(&animasyon, (GDExtensionVariantPtr)args[3]);
	ada_goster_impl(metin, ac_metin, bekliyor, animasyon);
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_ada_goster(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)ret;
	NSString *metin = gd_str_to_nsstring((GDExtensionConstStringPtr)args[0]);
	NSString *ac_metin = gd_str_to_nsstring((GDExtensionConstStringPtr)args[1]);
	GDExtensionBool bekliyor = *(const GDExtensionBool *)args[2];
	GDExtensionBool animasyon = *(const GDExtensionBool *)args[3];
	ada_goster_impl(metin, ac_metin, bekliyor, animasyon);
}

static void call_ada_gizle(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)args; (void)argc; (void)ret;
	ada_gizle_impl();
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_ada_gizle(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)args; (void)ret;
	ada_gizle_impl();
}

static void call_ada_tiklandi_mi(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)args; (void)argc;
	GDExtensionBool ok = atomic_exchange(&g_ada_tiklandi, 0) ? 1 : 0;
	if (ret) {
		GDExtensionVariantFromTypeConstructorFunc from_bool = g_from_var(GDEXTENSION_VARIANT_TYPE_BOOL);
		from_bool(ret, &ok);
	}
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_ada_tiklandi_mi(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)args;
	if (ret) {
		*(GDExtensionBool *)ret = atomic_exchange(&g_ada_tiklandi, 0) ? 1 : 0;
	}
}

static void call_ada_uyari_bitti_mi(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)args; (void)argc;
	GDExtensionBool ok = atomic_exchange(&g_ada_uyari_bitti, 0) ? 1 : 0;
	if (ret) {
		GDExtensionVariantFromTypeConstructorFunc from_bool = g_from_var(GDEXTENSION_VARIANT_TYPE_BOOL);
		from_bool(ret, &ok);
	}
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_ada_uyari_bitti_mi(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)args;
	if (ret) {
		*(GDExtensionBool *)ret = atomic_exchange(&g_ada_uyari_bitti, 0) ? 1 : 0;
	}
}

static void call_ada_uyari_goster(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)ret;
	if (argc < 5) {
		if (err) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; err->argument = (int32_t)argc; err->expected = 5; }
		return;
	}
	NSString *baslik = var_to_nsstring(args[0]);
	NSString *alt = var_to_nsstring(args[1]);
	NSString *tur = var_to_nsstring(args[2]);
	NSString *ac_metin = var_to_nsstring(args[3]);
	GDExtensionTypeFromVariantConstructorFunc to_float = g_to_var(GDEXTENSION_VARIANT_TYPE_FLOAT);
	double sure = 3.6;
	to_float(&sure, (GDExtensionVariantPtr)args[4]);
	ada_uyari_goster_impl(baslik, alt, tur, ac_metin, sure);
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_ada_uyari_goster(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)ret;
	NSString *baslik = gd_str_to_nsstring((GDExtensionConstStringPtr)args[0]);
	NSString *alt = gd_str_to_nsstring((GDExtensionConstStringPtr)args[1]);
	NSString *tur = gd_str_to_nsstring((GDExtensionConstStringPtr)args[2]);
	NSString *ac_metin = gd_str_to_nsstring((GDExtensionConstStringPtr)args[3]);
	double sure = *(const double *)args[4];
	ada_uyari_goster_impl(baslik, alt, tur, ac_metin, sure);
}

static GDExtensionBool ada_gorunur_impl(void) {
	__block BOOL vis = NO;
	dispatch_block_t blk = ^{
		vis = (g_ada_win != nil && [g_ada_win isVisible] && g_ada_view != nil && !g_ada_view.retracting);
	};
	if ([NSThread isMainThread]) blk();
	else dispatch_sync(dispatch_get_main_queue(), blk);
	return vis ? 1 : 0;
}

static void call_ada_gorunur_mu(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	(void)ud; (void)inst; (void)args; (void)argc;
	GDExtensionBool ok = ada_gorunur_impl();
	if (ret) {
		GDExtensionVariantFromTypeConstructorFunc from_bool = g_from_var(GDEXTENSION_VARIANT_TYPE_BOOL);
		from_bool(ret, &ok);
	}
	if (err) err->error = GDEXTENSION_CALL_OK;
}

static void ptrcall_ada_gorunur_mu(void *ud, GDExtensionClassInstancePtr inst, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)ud; (void)inst; (void)args;
	if (ret) {
		*(GDExtensionBool *)ret = ada_gorunur_impl();
	}
}

static void register_ada_goster(gd_sn_t *cls) {
	gd_sn_t mn = sn_make("ada_goster");
	gd_sn_t a0 = sn_make("metin");
	gd_sn_t a1 = sn_make("ac_metin");
	gd_sn_t a2 = sn_make("bekliyor");
	gd_sn_t a3 = sn_make("animasyon");
	gd_sn_t empty_cls = sn_make("");
	gd_str_t hint;
	str_make(&hint, "");

	GDExtensionPropertyInfo args_info[4] = {
		{ .type = GDEXTENSION_VARIANT_TYPE_STRING, .name = &a0, .class_name = &empty_cls, .hint = 0, .hint_string = &hint, .usage = 6 },
		{ .type = GDEXTENSION_VARIANT_TYPE_STRING, .name = &a1, .class_name = &empty_cls, .hint = 0, .hint_string = &hint, .usage = 6 },
		{ .type = GDEXTENSION_VARIANT_TYPE_BOOL,   .name = &a2, .class_name = &empty_cls, .hint = 0, .hint_string = &hint, .usage = 6 },
		{ .type = GDEXTENSION_VARIANT_TYPE_BOOL,   .name = &a3, .class_name = &empty_cls, .hint = 0, .hint_string = &hint, .usage = 6 },
	};
	GDExtensionClassMethodArgumentMetadata metas[4] = {
		GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
		GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
		GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
		GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
	};

	GDExtensionClassMethodInfo mi;
	memset(&mi, 0, sizeof(mi));
	mi.name = &mn;
	mi.call_func = call_ada_goster;
	mi.ptrcall_func = ptrcall_ada_goster;
	mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
	mi.has_return_value = 0;
	mi.argument_count = 4;
	mi.arguments_info = args_info;
	mi.arguments_metadata = metas;

	g_reg_method(g_lib, cls, &mi);

	str_free(&hint);
	sn_free(&empty_cls);
	sn_free(&a3);
	sn_free(&a2);
	sn_free(&a1);
	sn_free(&a0);
	sn_free(&mn);
}

static void register_ada_uyari_goster(gd_sn_t *cls) {
	gd_sn_t mn = sn_make("ada_uyari_goster");
	gd_sn_t a0 = sn_make("baslik");
	gd_sn_t a1 = sn_make("alt");
	gd_sn_t a2 = sn_make("tur");
	gd_sn_t a3 = sn_make("ac_metin");
	gd_sn_t a4 = sn_make("sure");
	gd_sn_t empty_cls = sn_make("");
	gd_str_t hint;
	str_make(&hint, "");

	GDExtensionPropertyInfo args_info[5] = {
		{ .type = GDEXTENSION_VARIANT_TYPE_STRING, .name = &a0, .class_name = &empty_cls, .hint = 0, .hint_string = &hint, .usage = 6 },
		{ .type = GDEXTENSION_VARIANT_TYPE_STRING, .name = &a1, .class_name = &empty_cls, .hint = 0, .hint_string = &hint, .usage = 6 },
		{ .type = GDEXTENSION_VARIANT_TYPE_STRING, .name = &a2, .class_name = &empty_cls, .hint = 0, .hint_string = &hint, .usage = 6 },
		{ .type = GDEXTENSION_VARIANT_TYPE_STRING, .name = &a3, .class_name = &empty_cls, .hint = 0, .hint_string = &hint, .usage = 6 },
		{ .type = GDEXTENSION_VARIANT_TYPE_FLOAT,  .name = &a4, .class_name = &empty_cls, .hint = 0, .hint_string = &hint, .usage = 6 },
	};
	GDExtensionClassMethodArgumentMetadata metas[5] = {
		GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
		GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
		GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
		GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
		GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
	};

	GDExtensionClassMethodInfo mi;
	memset(&mi, 0, sizeof(mi));
	mi.name = &mn;
	mi.call_func = call_ada_uyari_goster;
	mi.ptrcall_func = ptrcall_ada_uyari_goster;
	mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
	mi.has_return_value = 0;
	mi.argument_count = 5;
	mi.arguments_info = args_info;
	mi.arguments_metadata = metas;

	g_reg_method(g_lib, cls, &mi);

	str_free(&hint);
	sn_free(&empty_cls);
	sn_free(&a4);
	sn_free(&a3);
	sn_free(&a2);
	sn_free(&a1);
	sn_free(&a0);
	sn_free(&mn);
}

static void register_noarg_void(gd_sn_t *cls, const char *mname, GDExtensionClassMethodCall cf, GDExtensionClassMethodPtrCall pf) {
	gd_sn_t mn = sn_make(mname);
	GDExtensionClassMethodInfo mi;
	memset(&mi, 0, sizeof(mi));
	mi.name = &mn;
	mi.call_func = cf;
	mi.ptrcall_func = pf;
	mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
	mi.has_return_value = 0;

	g_reg_method(g_lib, cls, &mi);

	sn_free(&mn);
}

static void register_bool_arg_void(gd_sn_t *cls, const char *mname, const char *argname, GDExtensionClassMethodCall cf, GDExtensionClassMethodPtrCall pf) {
	gd_sn_t mn = sn_make(mname);
	gd_sn_t an = sn_make(argname);
	gd_sn_t empty_cls = sn_make("");
	gd_str_t hint;
	str_make(&hint, "");

	GDExtensionPropertyInfo arg_info = {
		.type = GDEXTENSION_VARIANT_TYPE_BOOL,
		.name = &an,
		.class_name = &empty_cls,
		.hint = 0,
		.hint_string = &hint,
		.usage = 6 /* PROPERTY_USAGE_DEFAULT */,
	};
	GDExtensionClassMethodArgumentMetadata meta = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;

	GDExtensionClassMethodInfo mi;
	memset(&mi, 0, sizeof(mi));
	mi.name = &mn;
	mi.call_func = cf;
	mi.ptrcall_func = pf;
	mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
	mi.has_return_value = 0;
	mi.argument_count = 1;
	mi.arguments_info = &arg_info;
	mi.arguments_metadata = &meta;

	g_reg_method(g_lib, cls, &mi);

	str_free(&hint);
	sn_free(&empty_cls);
	sn_free(&an);
	sn_free(&mn);
}

static void register_noarg_bool(gd_sn_t *cls, const char *mname, GDExtensionClassMethodCall cf, GDExtensionClassMethodPtrCall pf) {
	gd_sn_t mn = sn_make(mname);
	gd_sn_t rn = sn_make("");
	gd_sn_t empty_cls = sn_make("");
	gd_str_t hint;
	str_make(&hint, "");

	GDExtensionPropertyInfo ret_info = {
		.type = GDEXTENSION_VARIANT_TYPE_BOOL,
		.name = &rn,
		.class_name = &empty_cls,
		.hint = 0,
		.hint_string = &hint,
		.usage = 6,
	};

	GDExtensionClassMethodInfo mi;
	memset(&mi, 0, sizeof(mi));
	mi.name = &mn;
	mi.call_func = cf;
	mi.ptrcall_func = pf;
	mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
	mi.has_return_value = 1;
	mi.return_value_info = &ret_info;
	mi.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;

	g_reg_method(g_lib, cls, &mi);

	str_free(&hint);
	sn_free(&empty_cls);
	sn_free(&rn);
	sn_free(&mn);
}

static void on_initialize(void *userdata, GDExtensionInitializationLevel p_level) {
	(void)userdata;
	if (p_level != GDEXTENSION_INITIALIZATION_SCENE) {
		return;
	}
	gd_sn_t cls = sn_make("MacPencere");
	gd_sn_t parent = sn_make("Object");
	GDExtensionClassCreationInfo6 info;
	memset(&info, 0, sizeof(info));
	info.is_exposed = 1;
	info.is_runtime = 1;
	info.create_instance_func = mp_create;
	info.free_instance_func = mp_free;

	g_reg_class(g_lib, &cls, &parent, &info);
	register_bool_arg_void(&cls, "dock_gizle", "gizle", call_dock_gizle, ptrcall_dock_gizle);
	register_bool_arg_void(&cls, "pencere_temizle", "tum_masaustuler", call_pencere_temizle, ptrcall_pencere_temizle);
	register_noarg_bool(&cls, "erisim_var_mi", call_erisim_var_mi, ptrcall_erisim_var_mi);
	register_noarg_void(&cls, "one_getir", call_one_getir, ptrcall_one_getir);
	register_bool_arg_void(&cls, "masaustu_modu", "etkin", call_masaustu_modu, ptrcall_masaustu_modu);
	register_bool_arg_void(&cls, "pencere_gizle", "gizle", call_pencere_gizle, ptrcall_pencere_gizle);
	register_ada_goster(&cls);
	register_ada_uyari_goster(&cls);
	register_noarg_void(&cls, "ada_gizle", call_ada_gizle, ptrcall_ada_gizle);
	register_noarg_bool(&cls, "ada_tiklandi_mi", call_ada_tiklandi_mi, ptrcall_ada_tiklandi_mi);
	register_noarg_bool(&cls, "ada_uyari_bitti_mi", call_ada_uyari_bitti_mi, ptrcall_ada_uyari_bitti_mi);
	register_noarg_bool(&cls, "ada_gorunur_mu", call_ada_gorunur_mu, ptrcall_ada_gorunur_mu);

	sn_free(&parent);
	sn_free(&cls);
}

static void on_deinitialize(void *userdata, GDExtensionInitializationLevel p_level) {
	(void)userdata;
	if (p_level != GDEXTENSION_INITIALIZATION_SCENE) {
		return;
	}
	if (g_ada_view) {
		[g_ada_view stopAnim];
		if (g_ada_view.peekTimer) { [g_ada_view.peekTimer invalidate]; g_ada_view.peekTimer = nil; }
		if (g_ada_view.alertTimer) { [g_ada_view.alertTimer invalidate]; g_ada_view.alertTimer = nil; }
	}
	if (g_ada_win) {
		[g_ada_win orderOut:nil];
		[g_ada_win release];
		g_ada_win = nil;
	}
	if (g_ada_view) {
		[g_ada_view release];
		g_ada_view = nil;
	}
}

GDExtensionBool mac_pencere_init(GDExtensionInterfaceGetProcAddress p_get_proc_address, GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	g_lib = p_library;
	g_sn_new = (GDExtensionInterfaceStringNameNewWithUtf8Chars)(void *)p_get_proc_address("string_name_new_with_utf8_chars");
	g_str_new = (GDExtensionInterfaceStringNewWithUtf8Chars)(void *)p_get_proc_address("string_new_with_utf8_chars");
	g_str_to_utf8 = (GDExtensionInterfaceStringToUtf8Chars)(void *)p_get_proc_address("string_to_utf8_chars");
	g_get_dtor = (GDExtensionInterfaceVariantGetPtrDestructor)(void *)p_get_proc_address("variant_get_ptr_destructor");
	g_from_var = (GDExtensionInterfaceGetVariantFromTypeConstructor)(void *)p_get_proc_address("get_variant_from_type_constructor");
	g_to_var = (GDExtensionInterfaceGetVariantToTypeConstructor)(void *)p_get_proc_address("get_variant_to_type_constructor");
	g_reg_class = (GDExtensionInterfaceClassdbRegisterExtensionClass6)(void *)p_get_proc_address("classdb_register_extension_class6");
	g_reg_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)(void *)p_get_proc_address("classdb_register_extension_class_method");
	g_construct_obj = (GDExtensionInterfaceClassdbConstructObject3)(void *)p_get_proc_address("classdb_construct_object3");
	g_set_inst = (GDExtensionInterfaceObjectSetInstance)(void *)p_get_proc_address("object_set_instance");

	if (!g_sn_new || !g_str_new || !g_str_to_utf8 || !g_get_dtor || !g_from_var || !g_to_var || !g_reg_class || !g_reg_method || !g_construct_obj || !g_set_inst) {
		return 0;
	}

	r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r_initialization->userdata = NULL;
	r_initialization->initialize = on_initialize;
	r_initialization->deinitialize = on_deinitialize;
	return 1;
}
