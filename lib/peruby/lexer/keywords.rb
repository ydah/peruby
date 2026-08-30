# frozen_string_literal: true

module Peruby
  class Lexer
    # Perl keywords grouped by their grammar role.
    module Keywords
      RESERVED = %w[
        BEGIN CHECK END INIT UNITCHECK and cmp continue CORE do else elsif eq eval for foreach ge goto gt if
        last le local lt m my ne no or our package q qq qr qw redo require return s state sub tr unless until use
        when while xor y
      ].to_h { |word| [word, word.upcase.to_sym] }.freeze

      NAMED_UNARY = %w[
        abs chdir chomp chop chr defined delete each eof eval exists exp fc fileno gethostbyname getnetbyname
        getpgrp getprotobyname getpwnam getgrnam hex int keys lc lcfirst length localtime lock log lstat oct ord
        quotemeta readlink ref reverse scalar sin sqrt stat uc ucfirst umask undef values
      ].freeze

      LISTOP = %w[
        accept alarm all any bind binmode bless caller chown close closedir connect crypt dbmclose dbmopen die dump exec
        exit fcntl first flock fork formline getpeername getsockname getsockopt glob gmtime grep ioctl join kill link
        listen
        map mkdir msgctl msgget msgrcv msgsnd none open opendir pack pipe pop pos print printf prototype push read
        readdir reduce
        readline readpipe recv rename reset rindex rmdir say seek seekdir select semctl semget semop send setpgrp
        setsockopt shift shmctl shmget shmread shmwrite shutdown sleep socket socketpair sort splice split sprintf srand
        substr symlink syscall sysopen sysread sysseek system syswrite tell telldir tie tied time truncate unlink
        unpack unshift untie utime wait waitpid wantarray warn
      ].freeze

      FUNC0 = %w[caller eof getlogin getppid getpwnam time times wantarray].freeze
      SPECIAL_VARIABLES = ['_', '@', '!', '/', '\\', ',', '"', ';', '.', '0', '?', '$', '|', '^W', '^O', ']', '[',
                           '+', '-', '`', "'", '&'].freeze

      module_function

      def type(word, expect)
        return :CONSTANT if word == 'constant'
        return :NOT if word == 'not'
        return operator_word(word) if expect == :operator && operator_word(word)
        return word.upcase.to_sym if %w[print printf say sort map grep].include?(word)
        return RESERVED[word] if RESERVED.key?(word)
        return :NAMED_UNARY if NAMED_UNARY.include?(word)
        return :LISTOP if LISTOP.include?(word)
        return :FUNC if FUNC0.include?(word)

        nil
      end

      def operator_word(word)
        { 'x' => :REPEAT, 'lt' => :SLT, 'gt' => :SGT, 'le' => :SLE, 'ge' => :SGE,
          'eq' => :SEQ, 'ne' => :SNE, 'cmp' => :SCMP, 'and' => :AND, 'or' => :OR, 'xor' => :XOR }[word]
      end
    end
  end
end
