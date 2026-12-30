//
//  ctags_ios.m
//  ctagsios
//
//  Created by Terry on 9/14/17.
//  Copyright © 2017 Boogaloo. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <setjmp.h>
#import <pthread.h>
#import <ios_system/ios_system.h>

static jmp_buf _ctags_j_buf;
static int _ctags_offset = 1;
FILE * ctags_stdout;
FILE * ctags_stderr;

extern void ctags_exit(int ret) {
    longjmp(_ctags_j_buf, ret + _ctags_offset);
}

extern int ctags_vprintf(const char * restrict format, va_list ap) {
    FILE * fp = ctags_stdout;
    if (fp == NULL) {
        return -1;
    }
    
    return vfprintf(fp, format, ap);
}

extern int ctags_printf(const char * restrict format, ...) {
    va_list ap;
    va_start(ap, format);
    int ret = ctags_vprintf(format, ap);
    va_end(ap);
    
    return ret;
}

extern int ctags_puts(const char * s) {
    if (ctags_stdout == NULL) {
        return -1;
    }
    int ret = fputs(s, ctags_stdout);
    fputc('\n', ctags_stdout);
    
    return ret;
}

extern int ctags_putchar(int c) {
    if (ctags_stdout == NULL) {
        return -1;
    }
    
    return fputc(c, ctags_stdout);
}

extern const char * ctags_tmpdir(void) {
    return [NSTemporaryDirectory() UTF8String];
}

extern char * ctags_overlap_strcpy(char * dst, char * src) {
    char * tmp = (char *)malloc((size_t)(strlen(src) + 1) * sizeof(char));
    strcpy(tmp, src);
    strcpy(dst, tmp);
    free(tmp);
    
    return dst;
}

/*
 * ctags keeps its state in globals, so only one runs at a time. It ends with
 * exit(), which comes back here; it can't be cancelled halfway.
 */
static int run_ctags(int argc, char ** argv, FILE * out, FILE * err) {
    static pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
    int cancel_state;
    pthread_setcancelstate(PTHREAD_CANCEL_DISABLE, &cancel_state);
    pthread_mutex_lock(&mutex);
    ctags_stdout = out;
    ctags_stderr = err;
    int j_ret = setjmp(_ctags_j_buf);
    if (!j_ret) {
        ctags_main(argc, argv);
    } else {
        ctags_clean_up();
    }
    fflush(out);
    fflush(err);
    ctags_stdout = NULL;
    ctags_stderr = NULL;
    pthread_mutex_unlock(&mutex);
    pthread_setcancelstate(cancel_state, NULL);
    
    return j_ret ? j_ret - _ctags_offset : 0;
}

// the shell command (see Resources/extraCommandsDictionary.plist); found with
// dlsym(), so OTHER_LDFLAGS exports it
__attribute__((visibility("default")))
extern int ctags_command_main(int argc, char ** argv) {
    return run_ctags(argc, argv, thread_stdout, thread_stderr);
}

// :ictags; returns what it wrote to stdout and stderr
extern NSArray * call_ctags(int argc, char ** argv) {
    char * buf[2] = { NULL, NULL };
    size_t len[2] = { 0, 0 };
    FILE * out = open_memstream(&buf[0], &len[0]);
    FILE * err = open_memstream(&buf[1], &len[1]);
    run_ctags(argc, argv, out, err);
    fclose(out);
    fclose(err);
    NSMutableArray * result = [NSMutableArray array];
    for (int i = 0; i < 2; i++) {
        NSString * text = [[NSString alloc] initWithBytes:buf[i]
                                                   length:len[i]
                                                 encoding:NSUTF8StringEncoding];
        [result addObject:text ?: @""];
        free(buf[i]);
    }
    
    return result;
}
