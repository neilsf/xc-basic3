/**
 * XC=BASIC
 *
 * A BASIC cross compiler for MOS 6502-based machines
 *
 * Author: Csaba Fekete <feketecsaba@gmail.com>
 */

import std.stdio, std.string, std.getopt, std.file, std.path, std.conv,
    std.random, std.process, std.algorithm;
import core.stdc.stdlib;

import pegged.grammar;
import language.grammar;

import compiler.compiler, compiler.library, compiler.sourcefile;

import globals, optimizer;

// Program version
const string APP_VERSION = "v3.3.0";

/** Possible target options */
const string[] targetOpts = [
    "c64", // Commodore-64
    "vic20", // Commodore VIC-20 (unexpanded)
    "vic20_3k", // Commodore VIC-20 with 3k RAM expansion
    "vic20_8k", // Commodore VIC-20 with 8k RAM expansion
    "vic20_16k", // Commodore VIC-20 with 16k RAM expansion
    "vic20_24k", // Commodore VIC-20 with 24k RAM expansion
    "cplus4", // Commodore Plus/4
    "c16", // Commodore-16,
    "c128", // Commodore-128
    "pet2001", // Commodore PET2001
    "pet3008", // Commodore PET3000 series (8k RAM)
    "pet3016", // Commodore PET3000 series (16k RAM)
    "pet3032", // Commodore PET3000 series (32k RAM)
    "pet4016", // Commodore PET4000 series (16k RAM)
    "pet4032", // Commodore PET4000 series (32k RAM)
    "pet8032", // Commodore PET8000 series
    "x16", // Commander X16
    "mega65", // MEGA65,
    "nes" // Nintendo Entertainment System
];

// Command line options
private bool optimize = true;
private bool keepImCode = false;
version (Windows)
{
    private string dasm = "dasm.exe";
}
else
{
    private string dasm = "dasm";
}
private string symbolfile = "";
private string listfile = "";
private int verbosity = VERBOSITY_INFO;

private GetoptResult helpInformation;

/**
 * Application entry point
 */
void main(string[] args)
{
    checkLibrary();

    // Read and validate command line options
    try
    {
        helpInformation = getopt(args, "target|t", &target, "basic-loader|b",
                &basicLoader, "start-address|o", &startAddress,
                "max-address|m", &topAddress, "dasm|d", &dasm, "symbol|s",
                &symbolfile, "list|l", &listfile, "optimize|p",
                &optimize, "keep-imcode|k", &keepImCode, "verbosity|v",
                &verbosity, "inline-data|i", &inlineData, "zerofill-vars|z", &zerofillVars,
                "nes-rom|r", &nesRomSize, "nes-ram|a", &nesRamSize,
                "nes-charrom|c", &nesCharRomFile);
    }
    catch (Exception e)
    {
        stderr.writeln(e.msg);
        exit(1);
    }

    if (helpInformation.helpWanted)
    {
        displayHelp(0);
    }

    validateOptions(args);
    
    if (target == "nes")
    {
        if (startAddress != -1)
        {
            stderr.writeln("WARNING: The start address option is ignored for the NES target, "
                    ~ "the start address depends on the ROM size (--nes-rom).");
        }
		basicLoader = false;
	}
    else if (nesRomSize != 16 || nesRamSize != 0 || nesCharRomFile != "")
    {
        stderr.writeln("WARNING: The --nes-rom, --nes-ram and --nes-charrom options only have an effect "
                ~ "for the NES target.");
    }
    
    setStartAddress();
    setEndAddress();

    const string fileName = args[1];
    string outName;
    if (args.length >= 3)
    {
        outName = args[2];
    }
    else
    {
		const string ext = target == "nes" ? "nes" : "prg";
        outName = to!string(fileName.withExtension(ext));
        if (verbosity >= VERBOSITY_NOTICE)
        {
            stdout.writeln("** NOTICE ** Output file not specified, defaulting to " ~ outName);
        }
    }

    Compiler compiler = new Compiler();
    // Compile standard headers
    const string stdHeadersName = getLibraryDir() ~ "/headers.bas";
    SourceFile source = SourceFile.get(stdHeadersName);
    compiler.compileSourceFile(source);
    // Compile any machine specific headers
    const string targetHeadersName = getLibraryDir() ~ "/headers_" ~ getTargetFamily(target)
        ~ ".bas";
    if (exists(targetHeadersName))
    {
        source = SourceFile.get(targetHeadersName);
        compiler.compileSourceFile(source);
    }
    // Compile the program
    compiler.compilingUserCode = true;
    immutable string currentDir = getcwd();
    chdir(dirName(fileName));
    source = SourceFile.get(baseName(fileName));
    compiler.compileSourceFile(source);
    compiler.doPostChecks();
    chdir(currentDir);

    // Write intermediate code to temp file
    auto rnd = Random(unpredictableSeed);
    auto u = uniform!uint(rnd);

    const string tmpdir = tempDir();
    string asmFilename = tmpdir ~ "xcbtmp_" ~ to!string(u, 16) ~ ".asm";
    string tmpSymbolfile = tmpdir ~ "xcbtmp_" ~ to!string(u, 16) ~ ".sym";

    File outfile = File(asmFilename, "w");
    if (optimize)
    {
        OptimizerPass optimizer = new Optimizer();
        optimizer.setInCode(compiler.getImCode().getCode());
        optimizer.run();
        outfile.write(optimizer.getOutCode());
    }
    else
    {
        outfile.write(compiler.getImCode().getCode());
    }

    outfile.close();

    string[] dasmArgs = [dasm, asmFilename, "-o" ~ outName, "-s" ~ tmpSymbolfile];
    if (listfile != "") dasmArgs ~= "-l" ~ listfile;
    if (target == "nes") dasmArgs ~= "-f3";
	
    auto dasmCmd = execute(dasmArgs);

    if (!keepImCode)
    {
        try
        {
            remove(asmFilename);
        }
        catch (Exception e)
        {
            // There has been an error while removing the file
            // it's okay, since it's in a temp dir, it'll be removed anyway
        }

    }
    else
    {
        copy(asmFilename, to!string(fileName.withExtension("asm")));
        remove(asmFilename);
        stdout.writeln("File containing intermediate code kept in " ~ to!string(
                fileName.withExtension("asm")));
    }

    if (dasmCmd.status != 0)
    {
        stderr.writeln(
                "** ERROR ** There has been an error while trying to execute DASM, please see the message below.");
        stderr.writeln("Tried to execute: " ~ dasmArgs.join(" "));
        stderr.writeln(dasmCmd.output);
        if (target == "nes" && dasmCmd.output.canFind("Origin Reverse-indexed"))
        {
            stderr.writeln("The program, the library and the data don't fit in the NES PRG-ROM. "
                    ~ "Reduce the size of the program or use the --nes-rom=32 option.");
        }
        stderr.writeln("Please submit this bug to https://github.com/neilsf/xc-basic3/issues");
        exit(1);
    }
    else
    {
        if (target == "nes" && nesChrBanks > 0)
        {
            const string tmpName = outName ~ "~";
            try
            {
                concatenateFiles(outName, nesCharRomFile, tmpName, NES_CHR_BANK_SIZE);
                rename(tmpName, outName);
            }
            catch (Exception e)
            {
                stderr.writeln("Error appending Char ROM file: ", e.msg);
                if (exists(tmpName))
                {
                    remove(tmpName);
                }
                exit(1);
            }
        }
		if (verbosity == VERBOSITY_INFO)
        {
            displayInformation(tmpSymbolfile);
        }
        if (symbolfile != "")
        {
            copy(tmpSymbolfile, symbolfile);
        }
        remove(tmpSymbolfile);
        exit(0);
    }
}

/**
 * Checks if provided options are valid
 */
private void validateOptions(string[] args)
{
    if (args.length < 2)
    {
        stderr.writeln("Too few command line options. Use --help for more information.");
        exit(1);
    }

    if (!canFind(targetOpts, target))
    {
        stderr.writeln(
                "'" ~ target ~ "' is not a valid target. Possible values are: " ~ targetOpts.join(
                ", "));
        exit(1);
    }

    if (topAddress < -1 || topAddress > 0xffff)
    {
        stderr.writeln("Invalid max address: " ~ to!string(topAddress));
        exit(1);
    }
    
    if (zerofillVars && target == "nes")
    {
		stderr.writeln("The -z (--zerofill-vars) option is not available for the NES target");
        exit(1);
	}
	
	if (!canFind([16, 32], nesRomSize))
	{
		stderr.writeln("Invalid value for NES ROM size (must be 16 or 32)");
        exit(1);
	}
	
	if (!canFind([0, 1, 2, 4, 8], nesRamSize))
	{
		stderr.writeln("Invalid value for NES RAM size (must be 1, 2, 4 or 8, or omit the option for no extra RAM)");
        exit(1);
	}
	
	if (nesCharRomFile != "" && !exists(nesCharRomFile))
	{
		stderr.writeln("NES Char ROM file not found: " ~ nesCharRomFile);
        exit(1);
	}

	if (target == "nes" && nesCharRomFile != "")
	{
		// Mapper 0 supports a single 8 KB CHR-ROM bank. Smaller files are padded to that size.
		const ulong chrSize = getSize(nesCharRomFile);
		if (chrSize > NES_CHR_BANK_SIZE)
		{
			stderr.writeln("NES Char ROM file is too large (" ~ to!string(chrSize)
				~ " bytes, the maximum is " ~ to!string(NES_CHR_BANK_SIZE) ~ ")");
			exit(1);
		}
		// An empty file is the same as having no CHR-ROM at all (CHR-RAM)
		nesChrBanks = chrSize > 0 ? 1 : 0;
	}
}

/**
 * Display help message and exit
 */
private void displayHelp(int exitCode, string errorMsg = "")
{
    stdout.writeln(errorMsg ~ `
XC=BASIC compiler version ` ~ APP_VERSION ~ " (" ~ __DATE__ ~ ")" ~ `
Copyright (c) 2019-` ~ __DATE__[7 .. 11] ~ ` by Csaba Fekete (see LICENSE)
Usage: xcbasic3 [options] <inputfile> <outputfile> [options]
Options:
   -t
  --target=         Target machine. Possible values: ` ~ targetOpts.join(", ") ~ `.
                    Defaults to "c64".

   -b
  --basic-loader=   Include a BASIC loader. Turned on by default (true) - except for NES target.

   -o
  --start-address=  Change the default start address. Please provide a decimal number. Has no effect if
                    --basic-loader=true.

   -m
  --max-address=    Change the default top address.
                    If the program and its data overgrow the top address, a warning will be emitted.
                    Please provide a decimal number.

   -k
  --keep-imcode=    By default, the intermediate assembly code will be deleted after successful
                    assembly. Set this to TRUE if you wan to keep it.

   -d
  --dasm=           Path to the DASM executable.
                    Not required if DASM is in your PATH or in the working dir.

   -s
  --symbol=         Symbol dump file name. Provide a file name if you want to generate a symbol dump.

   -l
  --list=           List file name. This is passed to DASM as it is.

   -p
  --optimize        Output optimized (faster and smaller) code. Turned on by default (true).

   -i
  --inline-data=    If set to true, DATA statements are compiled at the current origin.
                    Otherwise, they get compiled after code. Defaults to false.

   -z
  --zerofill-vars=  If set to true, the space for variables will be initialized with zeroes.
                    Makes the output larger. Defaults to false.
   -r
  --nes-rom=        NES cartridge ROM image size, in kilobytes (16 or 32).
   
   -a
  --nes-ram=        Extra RAM added to NES cartridge image, in kilobytes (1, 2, 4 or 8).
      
   -c
  --nes-charrom=    Char ROM file to attach to NES cartridge image (at most 8192 bytes,
                    padded with zeroes to 8192). If omitted, the cartridge has CHR-RAM.
  
   -h
  --help            Show this help
`);
    exit(exitCode);
}

/**
 * Check if XC=BASIC library exists, display error message if it doesn't
 */
private void checkLibrary()
{
    if (!exists(getLibraryPath()))
    {
        stderr.writeln("XC=BASIC library was not found in \"" ~ getLibraryDir()
                ~ "\". Please make sure the directory exists and contains the library files.");
        exit(1);
    }
}

/**
 * Fetch symbol addresses from the symbol list provided by DASM
 * Extend the list in symbolNames to get more
 */
private int[string] getSymbols(string tmpSymbolfile)
{
    const string[] symbolNames = [
        "prg_start", "library_start", "data_start", "vars_start", "vars_end",
        "STACKFRAME_TOP"
    ];
    int[string] symbols;
    auto lines = slurp!(string, string, string)(tmpSymbolfile, "%s %s %s");
    foreach (key, value; lines)
    {
        if (canFind(symbolNames, value[0]))
        {
            symbols[value[0]] = to!int(value[1], 16);
        }
    }
    return symbols;
}

/**
 * Display information about the compiled program
 */
private void displayInformation(string tmpSymbolfile)
{
    bool hasVars = false;
    string asHex(int number)
    {
        return to!string(rightJustifier(to!string(number, 16), 4, '0'));
    }

    int[string] symbols = getSymbols(tmpSymbolfile);

    const string separator = "+---------------+-------+-------+";
    stdout.writeln("Complete. (0)");
    stdout.writeln(separator ~ "\n|    Segment    | Start |  End  |\n" ~ separator);
    if (basicLoader)
    {
        stdout.writeln("|BASIC Loader   | $" ~ asHex(
                startAddress) ~ " | $" ~ asHex(symbols["prg_start"] - 1) ~ " |");
    }
    stdout.writeln("|Program code   | $" ~ asHex(
            symbols["prg_start"]) ~ " | $" ~ asHex(symbols["library_start"] - 1) ~ " |");
    if (symbols["data_start"] > symbols["library_start"])
    {
        stdout.writeln("|Runtime lib.   | $" ~ asHex(
                symbols["library_start"]) ~ " | $" ~ asHex(symbols["data_start"] - 1) ~ " |");
    }
    if (symbols["vars_start"] > symbols["data_start"])
    {
        stdout.writeln("|Data & Strings | $" ~ asHex(
                symbols["data_start"]) ~ " | $" ~ asHex(symbols["vars_start"] - 1) ~ " |");
    }
    if (symbols["vars_end"] > symbols["vars_start"])
    {
        stdout.writeln("|Variables" ~ (zerofillVars ? " " : "*") ~ "     | $" ~ asHex(
                symbols["vars_start"]) ~ " | $" ~ asHex(symbols["vars_end"] - 1) ~ " |");
        hasVars = true;
    }
    uint stack_top = symbols["STACKFRAME_TOP"] - 1;
    uint str_workarea = stack_top + 256;
    stdout.writeln("|Function stack*| ????? | $" ~ asHex(stack_top) ~ " | ");
    stdout.writeln("|String stack*  | $" ~ asHex(
            str_workarea - 255) ~ " | $" ~ asHex(str_workarea) ~ " | ");
    stdout.writeln(separator);
    stdout.writeln("(*) Uninitialized segment.");

    if (target == "nes" && symbols["vars_end"] > NES_VARS_LIMIT)
    {
        stdout.writeln("WARNING: The program has been successfully compiled, but its variables end at $"
                ~ asHex(symbols["vars_end"] - 1) ~ ". They overlap the function and string stacks. "
                ~ "NES variables must fit between $0300 and $" ~ asHex(NES_VARS_LIMIT - 1) ~ ".");
    }

    if (symbols["vars_end"] >= topAddress)
    {
        stdout.writeln("WARNING: The program has been successfully compiled, but it can't fit between $" ~ asHex(
                startAddress) ~ " and $" ~ asHex(
                topAddress) ~ ". Use the -m option to change the top address.");
    }
}

/**
 * Appends `file2` to `file1` and write the output to `output`.
 * `file2` is padded with zeroes to `padTo` bytes, if it is shorter.
 */
private void concatenateFiles(string file1, string file2, string output, ulong padTo = 0)
{
    auto outFile = File(output, "wb");
    scope(exit) outFile.close();

    ulong lastFileSize = 0;
    foreach (name; [file1, file2])
    {
        auto inFile = File(name, "rb");
        ubyte[8192] buffer;
        lastFileSize = 0;

        while (true)
        {
            auto chunk = inFile.rawRead(buffer[]);
            if (chunk.length == 0)
                break;

            outFile.rawWrite(chunk);
            lastFileSize += chunk.length;
        }
    }

    if (lastFileSize < padTo)
    {
        outFile.rawWrite(new ubyte[cast(size_t)(padTo - lastFileSize)]);
    }
}
