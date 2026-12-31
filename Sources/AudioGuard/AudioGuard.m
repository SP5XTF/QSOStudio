#import "AudioGuard.h"

NSString *const QSOAudioExceptionDomain = @"QSOStudio.AudioException";

static NSError *errorFrom(NSException *exception) {
    NSString *text = [NSString stringWithFormat:@"%@: %@", exception.name, exception.reason ?: @"-"];
    return [NSError errorWithDomain:QSOAudioExceptionDomain code:1 userInfo:@{NSLocalizedDescriptionKey: text}];
}

static NSError *failure(NSError *_Nullable error) {
    return error ?: [NSError errorWithDomain:QSOAudioExceptionDomain code:2 userInfo:nil];
}

NSError *QSOAudioSetInput(AVAudioEngine *engine, AudioDeviceID device) {
    @try {
        NSError *error = nil;
        return [engine.inputNode.AUAudioUnit setDeviceID:device error:&error] ? nil : failure(error);
    } @catch (NSException *exception) { return errorFrom(exception); }
}

NSError *QSOAudioSetOutput(AVAudioEngine *engine, AudioDeviceID device) {
    @try {
        NSError *error = nil;
        return [engine.outputNode.AUAudioUnit setDeviceID:device error:&error] ? nil : failure(error);
    } @catch (NSException *exception) { return errorFrom(exception); }
}

NSError *QSOAudioInstallTap(AVAudioNode *node, AVAudioFrameCount bufferSize, AVAudioFormat *format, AVAudioNodeTapBlock block) {
    @try {
        [node installTapOnBus:0 bufferSize:bufferSize format:format block:block];
        return nil;
    } @catch (NSException *exception) { return errorFrom(exception); }
}

NSError *QSOAudioConnect(AVAudioEngine *engine, AVAudioPlayerNode *player, AVAudioFormat *format) {
    @try {
        [engine connect:player to:engine.mainMixerNode format:format];
        return nil;
    } @catch (NSException *exception) { return errorFrom(exception); }
}

NSError *QSOAudioStart(AVAudioEngine *engine) {
    @try {
        NSError *error = nil;
        [engine prepare];
        return [engine startAndReturnError:&error] ? nil : failure(error);
    } @catch (NSException *exception) { return errorFrom(exception); }
}

NSError *QSOAudioPlay(AVAudioPlayerNode *player, AVAudioTime *when) {
    @try {
        [player playAtTime:when];
        return nil;
    } @catch (NSException *exception) { return errorFrom(exception); }
}
