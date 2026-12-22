# frozen_string_literal: true

# Reader of the wire format of Protocol Buffers without schemas
class Cq::Protobuf
  WIRE_TYPE_VARINT = 0
  WIRE_TYPE_I64 = 1
  WIRE_TYPE_LEN = 2
  WIRE_TYPE_I32 = 5

  # Error of a broken message
  class Error < Cq::Error
  end

  class << self
    # Returns a hash from field numbers to arrays of values. A value of the LEN
    # wire type is a binary string, to be decoded by the caller as a string or
    # a message. Values of the other wire types are integers.
    def parse(bytes)
      new(bytes).fields
    end

    # Returns the first value at a path of field numbers of nested messages,
    # such as dig(payload, 19, 2), or nil if a field is missing.
    def dig(bytes, *numbers)
      numbers.reduce(bytes) { |message, number|
        return nil if !message.is_a?(String)

        parse(message).fetch(number, []).first
      }
    end
  end

  def initialize(bytes)
    @bytes = bytes.b
    @offset = 0
  end

  # Returns a hash from field numbers to arrays of values.
  def fields
    result = Hash.new { |hash, number| hash[number] = [] }
    while @offset < @bytes.bytesize
      key = varint
      result[key >> 3] << value(key & 7)
    end
    result
  end

  private

  def value(wire_type)
    case wire_type
    when WIRE_TYPE_VARINT
      varint
    when WIRE_TYPE_I64
      take(8).unpack1("Q<")
    when WIRE_TYPE_LEN
      take(varint)
    when WIRE_TYPE_I32
      take(4).unpack1("L<")
    else
      raise(Error, "unsupported wire type: #{wire_type}")
    end
  end

  def varint
    result = 0
    shift = 0
    loop do
      byte = take(1).ord
      result |= (byte & 0x7f) << shift
      return result if byte < 0x80

      shift += 7
      raise(Error, "too long varint") if shift >= 64
    end
  end

  def take(size)
    raise(Error, "truncated message") if @offset + size > @bytes.bytesize

    @bytes.byteslice(@offset, size).tap { @offset += size }
  end
end
