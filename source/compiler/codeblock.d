module compiler.codeblock;

import std.algorithm.mutation, std.algorithm.searching, std.range;

/** Represents a nestable code block */
class CodeBlock
{
    static const int TYPE_DO = 0;
    static const int TYPE_FOR = 1;
    static const int TYPE_FUNCTION = 2;
    static const int TYPE_IF = 3;
    static const int TYPE_SELECT = 4;

    protected static int idCounter;
    protected int id;
    protected int type;

    public bool hasElse = false;

    /** Class constructor */
    this(int type)
    {
        id = ++idCounter;
        this.type = type;
    }

    /** Getter method for id */
    public int getId()
    {
        return id;
    }

    /** Getter method for type */
    public int getType()
    {
        return type;
    }

    /** Get type as string (for error messages) */
    public string getTypeString()
    {
        switch (type)
        {
        case TYPE_DO:
            return "DO";
        case TYPE_FOR:
            return "FOR";
        case TYPE_FUNCTION:
            return "FUNCTION";
        case TYPE_IF:
            return "IF";
        case TYPE_SELECT:
            return "SELECT";
        default:
            return "";
        }
    }
}

/**
 * Simple implementation of a stack used for nested structures, e.g
 * IF, WHILE, FOR, etc
 */
struct Stack
{
    private CodeBlock[] elements;

    /** Push value onto stack */
    void push(CodeBlock block)
    {
        this.elements ~= block;
    }

    /** Pull value off of stack */
    CodeBlock pull()
    {
        if (elements.length == 0)
        {
            throw new Exception("Stack underflow");
        }
        else
        {
            CodeBlock top = this.elements[elements.length - 1];
            this.elements = this.elements.remove(elements.length - 1);
            return top;
        }
    }

    /** Read top value of stack without pulling it off */
    CodeBlock top()
    {
        if (elements.length == 0)
        {
            throw new Exception("Stack empty");
        }
        else
        {
            return this.elements[elements.length - 1];
        }
    }

    /** Returns the closest element that meets type criterion or null if none found */
    CodeBlock closest(int[] types)
    {
        foreach (CodeBlock key; retro(elements))
        {
            if (any!(type => type == key.getType())(types))
            {
                return key;
            }
        }
        return null;
    }

    /**
     * Returns all blocks of the given type that are nested inside block `until`
     * (or all of them if `until` is null), innermost first.
     */
    CodeBlock[] enclosed(int type, CodeBlock until = null)
    {
        CodeBlock[] result;
        foreach (CodeBlock block; retro(elements))
        {
            if (until !is null && block is until)
            {
                break;
            }
            if (block.getType() == type)
            {
                result ~= block;
            }
        }
        return result;
    }

    /** Returns wether the stack is empty */
    bool isEmpty()
    {
        return this.elements.length == 0;
    }
}
