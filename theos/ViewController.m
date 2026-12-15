#import "ViewController.h"
#import "KeychainStore.h"
#import <WebKit/WebKit.h>

@interface ViewController ()
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) NSTimer *syncTimer;
@property (nonatomic, copy) NSString *lastToken;
@property (nonatomic, copy) NSString *lastBase;
@property (nonatomic, assign) BOOL observedToken;
@end

@implementation ViewController

- (NSString *)cfgKey {
    return @"ha-panel.cfg.v1";
}

- (NSString *)defaultBase {
    return @"http://192.168.0.23";
}

- (NSString *)panelPath {
    return @"/local/panel/index.html";
}

- (NSString *)normalizedBase:(NSString *)value {
    NSString *s = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([s hasSuffix:@"/"]) {
        s = [s substringToIndex:s.length - 1];
    }
    return s.length ? s : [self defaultBase];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.039 green:0.051 blue:0.071 alpha:1.0];

    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    configuration.allowsInlineMediaPlayback = YES;
    self.webView = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:configuration];
    self.webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.webView];

    [self loadInitial];

    self.syncTimer = [NSTimer scheduledTimerWithTimeInterval:2.0
                                                      target:self
                                                    selector:@selector(syncFromWeb)
                                                    userInfo:nil
                                                     repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:self.syncTimer forMode:NSRunLoopCommonModes];
}

- (void)loadInitial {
    NSString *token = [KeychainStore loadAccount:@"token"] ?: @"";
    token = [token stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *base = [self normalizedBase:[KeychainStore loadAccount:@"base"]];
    self.lastToken = token;
    self.lastBase = base;
    [self loadPanelWithToken:token base:base];
}

- (void)loadPanelWithToken:(NSString *)token base:(NSString *)base {
    NSString *b = [self normalizedBase:base];
    NSMutableString *urlString = [NSMutableString stringWithFormat:@"%@%@", b, [self panelPath]];
    if (token.length > 0) {
        NSString *encodedBase = [b stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
        NSString *encodedToken = [token stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
        if (encodedBase && encodedToken) {
            [urlString appendFormat:@"#url=%@&token=%@", encodedBase, encodedToken];
        }
    }
    NSURL *url = [NSURL URLWithString:urlString];
    if (url) {
        [self.webView loadRequest:[NSURLRequest requestWithURL:url]];
    }
}

- (void)handleURL:(NSURL *)url {
    if (![url.scheme.lowercaseString isEqualToString:@"housepanel"]) {
        return;
    }
    NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    NSString *token = nil;
    for (NSURLQueryItem *item in components.queryItems) {
        if ([item.name isEqualToString:@"token"]) {
            token = item.value;
            break;
        }
    }
    if (token.length == 0) {
        return;
    }
    token = [token stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (token.length == 0) {
        return;
    }
    self.observedToken = YES;
    self.lastToken = token;
    [KeychainStore save:token forAccount:@"token"];
    [self loadPanelWithToken:token base:self.lastBase];
}

- (void)syncFromWeb {
    NSString *js = [NSString stringWithFormat:@"localStorage.getItem('%@')", [self cfgKey]];
    __weak typeof(self) weakSelf = self;
    [self.webView evaluateJavaScript:js completionHandler:^(id result, NSError *error) {
        ViewController *strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        NSDictionary *obj = nil;
        if ([result isKindOfClass:[NSString class]]) {
            NSData *data = [(NSString *)result dataUsingEncoding:NSUTF8StringEncoding];
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                obj = json;
            }
        }

        id tokenValue = obj[@"token"];
        if ([tokenValue isKindOfClass:[NSString class]]) {
            NSString *token = [(NSString *)tokenValue stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (token.length > 0) {
                strongSelf.observedToken = YES;
                if (![token isEqualToString:strongSelf.lastToken]) {
                    strongSelf.lastToken = token;
                    [KeychainStore save:token forAccount:@"token"];
                }
                id baseValue = obj[@"base"];
                if ([baseValue isKindOfClass:[NSString class]] && [(NSString *)baseValue length] > 0) {
                    NSString *base = [strongSelf normalizedBase:(NSString *)baseValue];
                    if (![base isEqualToString:strongSelf.lastBase]) {
                        strongSelf.lastBase = base;
                        [KeychainStore save:base forAccount:@"base"];
                    }
                }
                return;
            }
        }

        if (strongSelf.observedToken) {
            strongSelf.observedToken = NO;
            strongSelf.lastToken = @"";
            [KeychainStore deleteAccount:@"token"];
            [KeychainStore deleteAccount:@"base"];
        }
    }];
}

- (void)dealloc {
    [self.syncTimer invalidate];
}

@end
