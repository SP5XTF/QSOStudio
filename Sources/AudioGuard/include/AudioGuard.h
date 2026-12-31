// AVAudioEngine zgłasza część błędów wyjątkiem Objective-C (NSException). Swift nie umie go przechwycić, więc
// taki błąd zamykał cały program. Te funkcje wykonują jedno wywołanie i zamieniają wyjątek na NSError.
// Zwracają nil, gdy się udało.
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioToolbox/AUAudioUnit.h>
#import <CoreAudio/CoreAudio.h>

NS_ASSUME_NONNULL_BEGIN

/// Domena błędu powstałego z wyjątku; opis zawiera nazwę i treść wyjątku.
FOUNDATION_EXPORT NSString *const QSOAudioExceptionDomain;

/// Wejście silnika (powstaje przy pierwszym odczycie) na wskazanym urządzeniu.
FOUNDATION_EXPORT NSError *_Nullable QSOAudioSetInput(AVAudioEngine *engine, AudioDeviceID device);
FOUNDATION_EXPORT NSError *_Nullable QSOAudioSetOutput(AVAudioEngine *engine, AudioDeviceID device);
/// `format` nil - bieżący format wejścia.
FOUNDATION_EXPORT NSError *_Nullable QSOAudioInstallTap(AVAudioNode *node, AVAudioFrameCount bufferSize,
                                                        AVAudioFormat *_Nullable format, AVAudioNodeTapBlock block);
/// Odtwarzacz → mikser główny.
FOUNDATION_EXPORT NSError *_Nullable QSOAudioConnect(AVAudioEngine *engine, AVAudioPlayerNode *player, AVAudioFormat *format);
FOUNDATION_EXPORT NSError *_Nullable QSOAudioStart(AVAudioEngine *engine);
/// `when` nil - od razu. Wyjątek m.in. wtedy, gdy silnik zdążył stanąć, bo zniknęło urządzenie.
FOUNDATION_EXPORT NSError *_Nullable QSOAudioPlay(AVAudioPlayerNode *player, AVAudioTime *_Nullable when);

NS_ASSUME_NONNULL_END
