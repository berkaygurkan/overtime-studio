// Overtime macOS yapistirma yardimcisi.
// Kullanim: yapistir [claude|codex|opencode|antigravity]
// Erisilebilirlik izni (AXIsProcessTrusted) yoksa hemen 1 ile cikar (istem penceresi acmaz).
// En cok 3 sn bekler; hedef uygulama on planda olunca 400 ms sonra HALA on plandaysa Cmd+V gonderir.
// ENTER ASLA GONDERILMEZ.
#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>
#import <Carbon/Carbon.h>
#include <string.h>
#include <unistd.h>

static BOOL hedef_on_planda(const char *hedef) {
	NSRunningApplication *front = [[NSWorkspace sharedWorkspace] frontmostApplication];
	if (front == nil) return NO;
	NSString *ad = (front.localizedName ?: @"").lowercaseString;
	NSString *bid = (front.bundleIdentifier ?: @"").lowercaseString;

	if (!hedef || hedef[0] == '\0' || strcmp(hedef, "claude") == 0) {
		return [ad isEqualToString:@"claude"] || [bid containsString:@"claudefordesktop"];
	}
	if (strcmp(hedef, "codex") == 0) {
		return [ad isEqualToString:@"chatgpt"] || [ad isEqualToString:@"codex"] || [bid containsString:@"openai.codex"];
	}
	if (strcmp(hedef, "opencode") == 0) {
		return [ad isEqualToString:@"opencode"] || [bid containsString:@"opencode"];
	}
	if (strcmp(hedef, "antigravity") == 0) {
		return [ad isEqualToString:@"antigravity"] || [bid containsString:@"antigravity"];
	}
	return NO;
}

int main(int argc, const char **argv) {
	@autoreleasepool {
		if (!AXIsProcessTrusted()) {
			return 1;
		}
		const char *hedef = (argc >= 2) ? argv[1] : "claude";
		BOOL bulundu = NO;
		for (int i = 0; i < 60; i++) { // 3000 ms
			if (hedef_on_planda(hedef)) {
				bulundu = YES;
				break;
			}
			usleep(50000);
		}
		if (!bulundu) return 1;
		usleep(400000); // 400 ms sayfa gecisi
		if (!hedef_on_planda(hedef)) return 1;

		CGEventSourceRef src = CGEventSourceCreate(kCGEventSourceStateHIDSystemState);
		CGEventRef down = CGEventCreateKeyboardEvent(src, (CGKeyCode)kVK_ANSI_V, true);
		CGEventRef up = CGEventCreateKeyboardEvent(src, (CGKeyCode)kVK_ANSI_V, false);
		CGEventSetFlags(down, kCGEventFlagMaskCommand);
		CGEventSetFlags(up, kCGEventFlagMaskCommand);
		CGEventPost(kCGHIDEventTap, down);
		CGEventPost(kCGHIDEventTap, up);
		CFRelease(down);
		CFRelease(up);
		if (src) CFRelease(src);
		return 0;
	}
}
