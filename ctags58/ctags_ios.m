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

static char * tmpfile_with_name(const char * name) {
    char * template = (char *)[[NSString stringWithFormat:@"%@%s.XXXXXX",
                                NSTemporaryDirectory(), name] UTF8String];
    return mktemp(template);
}

static const char * assign_ctags_stream(FILE ** stream, const char * tmp_name) {
    char * tmpf = tmpfile_with_name(tmp_name);
    *stream = fopen(tmpf, "a+");
    
    return tmpf;
}

static NSString * get_contents_of_file(const char * path, FILE ** fp) {
    NSString * file = [NSString stringWithUTF8String:path];
    fflush(*fp);
    NSString * contents = [[NSString alloc]
                           initWithContentsOfFile:file
                           encoding:NSUTF8StringEncoding error:NULL];
    fclose(*fp);
    *fp = NULL;
    [[NSFileManager defaultManager] removeItemAtPath:file error:NULL];
    
    return contents;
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

// :ictags
extern NSArray * call_ctags(int argc, char ** argv) {
    FILE * out;
    FILE * err;
    const char * out_fn = assign_ctags_stream(&out, "ctags_stdout");
    const char * err_fn = assign_ctags_stream(&err, "ctags_stderr");
    run_ctags(argc, argv, out, err);
    NSString * stdout_contents = get_contents_of_file(out_fn, &out);
    NSString * stderr_contents = get_contents_of_file(err_fn, &err);
    
    return @[stdout_contents, stderr_contents];
}
